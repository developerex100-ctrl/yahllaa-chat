import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/stream_bearer_refresher.dart';

/// THE BEARER HAS TO OUTLIVE THE ROOM.
///
/// The UTD Stream engine mints `user_token` with a 60-minute TTL (measured
/// 2026-09-06: `exp - iat == 3600` on every mint) and the room kits adopt it
/// exactly once, on the join path — `adoptTokenResponse` has no renewal and
/// neither kit contains a single line of 401 handling. From minute 61 onward
/// every in-room call that session makes (seat take/move/kick, mic mute, ban,
/// role change, and the 15-second quality report) goes out with a dead bearer
/// and comes back `401 {"message":"Invalid or expired user token"}` — and every
/// one of those call sites reports failure by value, so nothing is heard.
///
/// [StreamBearerRefresher] is the renewal the kits do not have. What is locked
/// here is the behaviour a long room depends on:
///
///   1. The renewal is scheduled from the token's OWN `exp`, with a lead, so a
///      shorter-lived token is not renewed on a hard-coded 55-minute guess.
///   2. The engine's user token is `payload.signature` — TWO segments — so the
///      payload sits at index 0. Reading index 1 (the ordinary JWT position)
///      gets the signature and finds no expiry at all.
///   3. An unreadable token falls back to a fixed TTL instead of throwing on
///      the join path.
///   4. The loop renews repeatedly (a 3-hour room needs three renewals, not
///      one) and re-arms from each FRESH token's expiry.
///   5. A failed re-mint retries rather than giving the session up.
///   6. It stops the moment the session it belongs to is gone, and a refresh
///      already in flight when the room closes never adopts into the next room.
void main() {
  String tokenExpiringIn(Duration ttl, {int segments = 2}) {
    final payload = base64Url.encode(utf8.encode(json.encode({
      'sub': '23',
      'exp': DateTime.now().toUtc().add(ttl).millisecondsSinceEpoch ~/ 1000,
    })));
    // The engine emits payload.signature; a 3-segment build would be
    // header.payload.signature.
    return segments == 2 ? '$payload.sig' : 'hdr.$payload.sig';
  }

  group('expiry parsing', () {
    test('reads exp out of the engine two-segment token', () {
      final expiry = StreamBearerRefresher.expiryOf(
          tokenExpiringIn(const Duration(hours: 1)));
      expect(expiry, isNotNull);
      final left = expiry!.difference(DateTime.now().toUtc());
      expect(left.inMinutes, inInclusiveRange(59, 60));
    });

    test('also reads a three-segment JWT (payload at index 1)', () {
      final expiry = StreamBearerRefresher.expiryOf(
          tokenExpiringIn(const Duration(hours: 1), segments: 3));
      expect(expiry, isNotNull);
    });

    test('unreadable tokens yield null, never an exception', () {
      expect(StreamBearerRefresher.expiryOf(''), isNull);
      expect(StreamBearerRefresher.expiryOf('not-a-token'), isNull);
      expect(StreamBearerRefresher.expiryOf('!!!.@@@.###'), isNull);
      // Valid base64 JSON without an exp claim.
      final noExp = base64Url.encode(utf8.encode(json.encode({'sub': '1'})));
      expect(StreamBearerRefresher.expiryOf('$noExp.sig'), isNull);
    });
  });

  group('scheduling', () {
    final refresher = StreamBearerRefresher(
      lead: const Duration(minutes: 5),
      minDelay: const Duration(seconds: 30),
      fallbackTtl: const Duration(minutes: 55),
    );

    test('renews one lead ahead of the expiry the token itself declares', () {
      final delay =
          refresher.delayFor(tokenExpiringIn(const Duration(hours: 1)));
      // 60 minutes of life minus the 5-minute lead.
      expect(delay.inMinutes, inInclusiveRange(54, 55));
    });

    test('a token already inside the lead window renews at the floor, not now',
        () {
      final delay =
          refresher.delayFor(tokenExpiringIn(const Duration(minutes: 2)));
      expect(delay, refresher.minDelay);
      expect(delay.isNegative, isFalse);
    });

    test('an expired token still schedules forward, never a spin', () {
      final delay =
          refresher.delayFor(tokenExpiringIn(const Duration(minutes: -30)));
      expect(delay, refresher.minDelay);
    });

    test('an unreadable token falls back to the fixed TTL', () {
      expect(refresher.delayFor('garbage'), refresher.fallbackTtl);
    });
  });

  group('the loop', () {
    // Millisecond-scale durations on a fake clock: the timers fire when the test
    // elapses them, never when a loaded machine happens to get around to it.
    StreamBearerRefresher build() => StreamBearerRefresher(
          lead: const Duration(milliseconds: 40),
          retryDelay: const Duration(milliseconds: 10),
          minDelay: const Duration(milliseconds: 10),
          fallbackTtl: const Duration(milliseconds: 10),
        );

    test('renews again and again — a long room needs more than one', () {
      fakeAsync((async) {
      final refresher = build();
      var mints = 0;
      final adopted = <String>[];
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          mints++;
          return {'user_token': 'garbage', 'token': 'rtc-$mints'};
        },
        adopt: (data) => adopted.add(data['token'] as String),
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 150));
      refresher.stop();
      expect(mints, greaterThanOrEqualTo(3));
      expect(adopted, containsAllInOrder(['rtc-1', 'rtc-2', 'rtc-3']));
      });
    });

    test('re-arms from the FRESH token expiry, not the first one', () {
      fakeAsync((async) {
      final refresher = StreamBearerRefresher(
        lead: Duration.zero,
        retryDelay: const Duration(milliseconds: 10),
        minDelay: const Duration(milliseconds: 5),
        // The FIRST tick rides this (the seed token is unreadable) and must be
        // quick; every tick after it must ride the fresh token instead.
        fallbackTtl: const Duration(milliseconds: 10),
      );
      var mints = 0;
      refresher.start(
        // First tick comes from the fallback path...
        userToken: 'garbage',
        fetch: () async {
          mints++;
          // ...every later tick must come from THIS token, which is good for a
          // full minute — so no second mint may land inside the window below.
          // (exp is whole seconds, truncated: a 1 s token can really be 0.01 s
          // from expiry and re-arm inside the window; a minute cannot.)
          return {'user_token': tokenExpiringIn(const Duration(minutes: 1))};
        },
        adopt: (_) {},
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 100));
      expect(mints, 1);
      refresher.stop();
      });
    });

    test('a failed re-mint retries instead of abandoning the session',
        () {
      fakeAsync((async) {
      final refresher = build();
      var attempts = 0;
      var adopts = 0;
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          attempts++;
          if (attempts < 3) return null; // backend down / circuit breaker open
          return {'user_token': 'garbage'};
        },
        adopt: (_) => adopts++,
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 150));
      refresher.stop();
      expect(attempts, greaterThanOrEqualTo(3));
      expect(adopts, greaterThanOrEqualTo(1));
      });
    });

    test('a throwing re-mint is a retry, not a dead loop', () {
      fakeAsync((async) {
      final refresher = build();
      var attempts = 0;
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          attempts++;
          throw StateError('offline');
        },
        adopt: (_) => fail('must not adopt on failure'),
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 120));
      refresher.stop();
      expect(attempts, greaterThanOrEqualTo(2));
      });
    });

    test('a response without a user_token is a retry, never an empty bearer',
        () {
      fakeAsync((async) {
      final refresher = build();
      var attempts = 0;
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          attempts++;
          return {'token': 'rtc-only'}; // legacy engine: no user_token
        },
        adopt: (_) => fail('an empty bearer must never be adopted'),
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 120));
      refresher.stop();
      expect(attempts, greaterThanOrEqualTo(2));
      });
    });

    test('stops itself when the session it belongs to is gone', () {
      fakeAsync((async) {
      final refresher = build();
      var mints = 0;
      var alive = true;
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          mints++;
          return {'user_token': 'garbage'};
        },
        adopt: (_) {},
        isAlive: () => alive,
      );
      async.elapse(const Duration(milliseconds: 60));
      final seen = mints;
      alive = false;
      async.elapse(const Duration(milliseconds: 80));
      expect(mints, seen);
      expect(refresher.isRunning, isFalse);
      });
    });

    test('a refresh in flight when the room closes never adopts', () {
      fakeAsync((async) {
      final refresher = build();
      var adopts = 0;
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          // The room is torn down while this mint is still on the wire.
          refresher.stop();
          async.elapse(const Duration(milliseconds: 5));
          return {'user_token': 'garbage'};
        },
        adopt: (_) => adopts++,
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 80));
      expect(adopts, 0);
      });
    });

    test('start supersedes the previous room loop', () {
      fakeAsync((async) {
      final refresher = build();
      var first = 0;
      var second = 0;
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          first++;
          return {'user_token': 'garbage'};
        },
        adopt: (_) {},
        isAlive: () => true,
      );
      async.elapse(const Duration(milliseconds: 45));
      refresher.start(
        userToken: 'garbage',
        fetch: () async {
          second++;
          return {'user_token': 'garbage'};
        },
        adopt: (_) {},
        isAlive: () => true,
      );
      final frozen = first;
      async.elapse(const Duration(milliseconds: 80));
      refresher.stop();
      expect(first, frozen, reason: 'the old room must stop minting');
      expect(second, greaterThanOrEqualTo(1));
      });
    });
  });
}
