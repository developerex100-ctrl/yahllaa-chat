import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/push_kinds.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/auth/auth_module.dart';

/// A ban arrives as an FCM data message, `data` a JSON string with `kind: 'ban_changed'` and the event's own payload.
Map<String, dynamic> _push(Map<String, dynamic> payload, {String kind = 'ban_changed'}) => {
      'data': jsonEncode({'kind': kind, ...payload}),
    };

Map<String, dynamic> _banned({int seq = 10}) => {
      'type': 'account_banned',
      'seq': seq,
      'ban': {'scope': 'account', 'reason': 'Spam', 'permanent': true},
    };

Future<void> _signedIn() async {
  try {
    await SecureTokenStore.savePrimaryToken('token-1');
  } catch (_) {
    // no secure-storage plugin in a unit test: the in-memory copy is what the app reads
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<BanNotice> banned;
  late int storedSeq;

  setUp(() {
    banned = [];
    storedSeq = 0;
    BanPush.readSeq = () async => storedSeq;
    BanPush.writeSeq = (seq) async => storedSeq = seq;
    BanService.clear();
    BanService.presentBanned = banned.add;
    BanService.leaveActiveSession = () async {};
    BanService.signOut = () async {};
    PushKinds.clear();
    PushKinds.register(BanPush.pushKind);
  });

  tearDown(BanService.clear);

  test('the payload is the event without its kind, and only a ban push has one', () {
    expect(BanPush.payloadOf(_push(_banned())), _banned());
    expect(BanPush.payloadOf(_push(_banned(), kind: 'chat')), isNull);
    expect(BanPush.payloadOf({'data': 'not json'}), isNull);
    expect(BanPush.payloadOf({'data': ''}), isNull);
    expect(BanPush.payloadOf({}), isNull);
  });

  test('the app itself registers the ban kind: its auth module owns it', () async {
    PushKinds.clear();
    PushKinds.collect([AuthModule()]);

    expect(PushKinds.received(_push(_banned())), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(banned, hasLength(1));
  });

  test('an open app opens the banned screen from the push, through the push registry', () async {
    expect(PushKinds.received(_push(_banned())), isTrue);
    await Future<void>.delayed(Duration.zero);

    expect(banned.single.reason, 'Spam');
    expect(banned.single.isPermanent, isTrue);
  });

  test('a stale push (its seq is not above the last handled) does nothing', () async {
    PushKinds.received(_push(_banned(seq: 10)));
    await Future<void>.delayed(Duration.zero);
    PushKinds.received(_push(_banned(seq: 9)));
    await Future<void>.delayed(Duration.zero);

    expect(banned, hasLength(1));
  });

  test('a corrupt push never throws into the push path', () async {
    expect(() => BanPush.onForeground({'data': '{broken'}), returnsNormally);
    expect(banned, isEmpty);
  });

  test('in the background an account ban ends the local session', () async {
    await _signedIn();
    expect(SecureTokenStore.getCachedPrimaryToken(), 'token-1');

    await BanPush.onBackground(_push(_banned()));

    expect(SecureTokenStore.getCachedPrimaryToken(), isNull);
  });

  test('in the background a partial ban keeps the session, and so does an unrelated push', () async {
    await _signedIn();

    await BanPush.onBackground(_push({
      'type': 'restriction_applied',
      'seq': 11,
      'ban': {'scope': 'restriction', 'restriction': 'mic'},
    }));
    await BanPush.onBackground(_push({'type': 'ban_lifted', 'seq': 12, 'scope': 'restriction', 'restriction': 'mic'}));
    await BanPush.onBackground(_push(_banned(), kind: 'chat'));

    expect(SecureTokenStore.getCachedPrimaryToken(), 'token-1');
  });

  test('in the background a stale push (seq not above the last handled) changes nothing', () async {
    await _signedIn();
    await BanPush.onBackground(_push({'type': 'ban_lifted', 'seq': 20, 'scope': 'restriction', 'restriction': 'mic'}));
    expect(storedSeq, 20);

    // an older account ban arrives late: it must not end the session of someone whose later push said otherwise
    await BanPush.onBackground(_push(_banned(seq: 19)));
    expect(SecureTokenStore.getCachedPrimaryToken(), 'token-1');
    expect(storedSeq, 20);

    await BanPush.onBackground(_push(_banned(seq: 21)));
    expect(SecureTokenStore.getCachedPrimaryToken(), isNull);
    expect(storedSeq, 21);
  });

  test('an open app records the seq it handled, so the background isolate knows it', () async {
    BanPush.onForeground(_push(_banned(seq: 30)));
    await Future<void>.delayed(Duration.zero);

    expect(storedSeq, 30);
  });
}
