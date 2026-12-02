import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/partial_ban/partial_ban.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/realtime/ban_subscription.dart';
import 'package:general/src/core/realtime/realtime_link.dart';

/// `UserBanChanged` on the user's channel: the envelope is
/// `{event: 'UserBanChanged', payload: {type, ban | scope+restriction}}`.
Map<String, dynamic> _ban({
  String scope = 'account',
  String? restriction,
  Object? reason = 'Abusing',
  Object? expiresAt,
  bool permanent = true,
}) =>
    {
      'scope': scope,
      'type': scope == 'restriction' ? 'restriction' : 'normal',
      'restriction': restriction,
      'reason': reason,
      'banned_at': '2026-10-04T14:51:41+00:00',
      'expires_at': expiresAt,
      'permanent': permanent,
      'support': null,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> calls;
  late List<BanNotice> banned;
  late List<BanNotice> sheets;

  setUp(() {
    calls = [];
    banned = [];
    sheets = [];
    BanService.clear();
    BanService.partialBan = PartialBan.handler;
    BanService.presentBanned = (n) {
      calls.add('banned');
      banned.add(n);
    };
    PartialBan.presentRestriction = (n) {
      calls.add('sheet');
      sheets.add(n);
    };
    BanService.leaveActiveSession = () async => calls.add('leaveActiveSession');
    PartialBan.onRestricted('mic', () async => calls.add('leaveSeat'));
    BanService.signOut = () async => calls.add('signOut');
  });

  tearDown(BanService.clear);

  group('account_banned', () {
    test('opens the banned screen first, then leaves the room', () async {
      await BanService.onEvent({
        'type': 'account_banned',
        'ban': _ban(reason: 'Spam'),
      });
      expect(calls, ['banned', 'leaveActiveSession']);
      expect(banned.single.reason, 'Spam');
      expect(banned.single.isPermanent, isTrue);
      expect(banned.single.isRestriction, isFalse);
    });

    test('a device ban is the same screen', () async {
      await BanService.onEvent({
        'type': 'account_banned',
        'ban': _ban(scope: 'device'),
      });
      expect(calls, ['banned', 'leaveActiveSession']);
    });

    test('a timed ban carries its end date', () async {
      await BanService.onEvent({
        'type': 'account_banned',
        'ban': _ban(permanent: false, expiresAt: '2030-01-01T10:00:00+00:00'),
      });
      expect(banned.single.isPermanent, isFalse);
      expect(banned.single.expiresAt!.toUtc(), DateTime.utc(2030, 1, 1, 10));
    });
  });

  group('restriction_applied', () {
    test('mic: sheet, restricted, off the seat; chat stays open', () async {
      await BanService.onEvent({
        'type': 'restriction_applied',
        'ban': _ban(scope: 'restriction', restriction: 'mic'),
      });
      expect(calls, ['sheet', 'leaveSeat']);
      expect(PartialBan.isRestricted('mic'), isTrue);
      expect(PartialBan.writeLocked.value, isFalse);
      expect(banned, isEmpty);
    });

    test('write: locks the chat input, leaves the seat alone', () async {
      await BanService.onEvent({
        'type': 'restriction_applied',
        'ban': _ban(scope: 'restriction', restriction: 'write'),
      });
      expect(calls, ['sheet']);
      expect(PartialBan.writeLocked.value, isTrue);
    });

    test('other features: sheet and record only', () async {
      for (final r in ['reels', 'moments', 'open_room', 'send_gift']) {
        await BanService.onEvent({
          'type': 'restriction_applied',
          'ban': _ban(scope: 'restriction', restriction: r),
        });
        expect(PartialBan.isRestricted(r), isTrue, reason: r);
      }
      expect(calls.where((c) => c != 'sheet'), isEmpty);
    });

    test('a timed restriction stops counting after its end', () async {
      await BanService.onEvent({
        'type': 'restriction_applied',
        'ban': _ban(
          scope: 'restriction',
          restriction: 'write',
          permanent: false,
          expiresAt: '2030-01-01T10:00:00+00:00',
        ),
      });
      expect(
          PartialBan.isRestricted('write', now: DateTime.utc(2029, 12, 31)),
          isTrue);
      expect(PartialBan.isRestricted('write', now: DateTime.utc(2030, 1, 2)),
          isFalse);
    });

    test('an HTTP 377 records the restriction too', () {
      BanService.onRefusal(BanNotice.fromBanMap(
          _ban(scope: 'restriction', restriction: 'write')));
      expect(PartialBan.writeLocked.value, isTrue);
      expect(calls, ['sheet']);
    });
  });

  group('ban_lifted', () {
    test('restriction: only that one is cleared, nobody is signed out',
        () async {
      for (final r in ['write', 'mic']) {
        await BanService.onEvent({
          'type': 'restriction_applied',
          'ban': _ban(scope: 'restriction', restriction: r),
        });
      }
      calls.clear();
      await BanService.onEvent(
        {'type': 'ban_lifted', 'scope': 'restriction', 'restriction': 'write'},
      );
      expect(PartialBan.writeLocked.value, isFalse);
      expect(PartialBan.isRestricted('mic'), isTrue);
      expect(calls, isEmpty);
    });

    test('account: restrictions cleared and the user goes to sign-in',
        () async {
      await BanService.onEvent({
        'type': 'restriction_applied',
        'ban': _ban(scope: 'restriction', restriction: 'write'),
      });
      calls.clear();
      await BanService.onEvent({'type': 'ban_lifted', 'scope': 'account'});
      expect(calls, ['signOut']);
      expect(PartialBan.writeLocked.value, isFalse);
      expect(PartialBan.restrictions.value, isEmpty);
    });
  });

  test('malformed or unknown payloads are ignored, never thrown', () async {
    for (final bad in [
      null,
      'x',
      <String, dynamic>{},
      {'type': 'account_banned'},
      {'type': 'restriction_applied', 'ban': 'nope'},
      {'type': 'something_new'},
    ]) {
      await BanService.onEvent(bad);
    }
    expect(calls, isEmpty);
  });

  group('through the base ban subscription', () {
    late _FakeLink link;

    setUp(() {
      link = _FakeLink();
      BanSubscription.attach(link, 1);
    });

    tearDown(BanSubscription.detach);

    Map<String, dynamic> envelope(Map<String, dynamic> payload) => payload;

    test('the envelope reaches BanService', () async {
      link.emit('UserBanChanged',
          envelope({'type': 'account_banned', 'ban': _ban(reason: 'Spam')}));
      await Future<void>.delayed(Duration.zero);
      expect(calls, ['banned', 'leaveActiveSession']);
      expect(banned.single.reason, 'Spam');
    });

    test('a restriction event over the wire locks the chat input', () async {
      link.emit(
          'UserBanChanged',
          envelope({
            'type': 'restriction_applied',
            'ban': _ban(scope: 'restriction', restriction: 'write'),
          }));
      await Future<void>.delayed(Duration.zero);
      expect(PartialBan.writeLocked.value, isTrue);
    });
  });

  test('the sign-out path clears restrictions', () {
    final src = File('lib/src/core/network/dio_factory.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(src, contains('AuthService().clearToken();\n      BanService.clear();'));
  });
}

class _FakeLink implements RealtimeLink {
  final _events = StreamController<RealtimeEvent>.broadcast();

  void emit(String event, Map<String, dynamic> payload) => _events.add(
      RealtimeEvent(channel: 'private-user.1', event: event, payload: payload));

  @override
  Stream<RealtimeEvent> subscribe(String channel) => _events.stream;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<bool> get connection => const Stream<bool>.empty();

  @override
  Stream<void> get onConnectionEstablished => const Stream<void>.empty();

  @override
  Stream<WatchlistChange> get watchlist => const Stream<WatchlistChange>.empty();

  @override
  Future<String?> get socketId async => null;

  @override
  Future<void> signIn() async {}

  @override
  Future<void> trigger(String channel, String event, Map<String, dynamic> data) async {}

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> unsubscribe(String channel) async {}
}
