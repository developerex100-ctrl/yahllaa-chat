import 'package:general/src/components/partial_ban/partial_ban.dart';
import 'package:general/src/components/utd_stream/stream_composer_gate.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
// ignore: implementation_imports
import 'package:utd_audio_room_kit/src/core/room_manager.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

Map<String, dynamic> _ban() => {
      'scope': 'account',
      'type': 'normal',
      'restriction': null,
      'reason': 'x',
      'banned_at': '2026-10-04T14:51:41+00:00',
      'expires_at': null,
      'permanent': true,
      'support': null,
    };

Map<String, dynamic> _writeApplied(int seq) => {
      'type': 'restriction_applied',
      'seq': seq,
      'ban': {
        ..._ban(),
        'scope': 'restriction',
        'type': 'restriction',
        'restriction': 'write',
      },
    };

String _body(String path) {
  final f = File(path);
  return f.readAsStringSync().replaceAll('\r\n', '\n');
}

void main() {
  setUp(() {
    BanService.clear();
    BanService.partialBan = PartialBan.handler;
    PartialBan.presentRestriction = (_) {};
    BanService.presentBanned = (_) {};
    BanService.leaveActiveSession = () async {};
    PartialBan.onRestricted('mic', () async {});
    BanService.signOut = () async {};
  });
  tearDown(BanService.clear);

  group('one gate covers every sender (emoji, quick games, lucky box, gifts)',
      () {
    // Every one of those calls chatController.sendMessage, which asks
    // canSendChat before it publishes. So the gate is what is under test, on the
    // kit's real controller.
    late UTDChatController chat;
    late ValueNotifier<bool> chatBanned;
    late int asked;

    setUp(() {
      chat = UTDChatController(UTDRoomManager());
      chatBanned = ValueNotifier(false);
      asked = 0;
      final gate = streamComposerGate(null, chatBanned);
      chat.canSendChat = () {
        asked++;
        return gate();
      };
    });

    test('open: the gate lets an emoji / quick message through', () async {
      await chat.sendMessage('😀', userData: {'type': 'emoji'});
      expect(asked, 1, reason: 'sendMessage must consult the gate');
      expect(chat.canSendChat!(), isTrue);
    });

    test('write restriction applied: the same send is refused', () async {
      await BanService.onEvent(_writeApplied(10));
      expect(PartialBan.writeLocked.value, isTrue);

      final sent = await chat.sendMessage('😀', userData: {'type': 'emoji'});
      expect(sent, isFalse);
      expect(asked, 1);
      expect(chat.canSendChat!(), isFalse);
    });

    test('lifting the restriction reopens it', () async {
      await BanService.onEvent(_writeApplied(10));
      await BanService.onEvent({
        'type': 'ban_lifted',
        'seq': 11,
        'scope': 'restriction',
        'restriction': 'write',
      });
      expect(chat.canSendChat!(), isTrue);
    });

    test('the room chat ban closes it too, and an existing gate is kept', () {
      final locked = streamComposerGate(() => false, ValueNotifier(false));
      expect(locked(), isFalse, reason: 'the kit comment lock is not dropped');

      chatBanned.value = true;
      expect(streamComposerGate(null, chatBanned)(), isFalse);
    });

    test('both room screens wire the gate when they build the controller', () {
      expect(
        _body('lib/src/features/room/presentation/room_screen.dart'),
        contains('streamComposerGate('),
      );
      expect(
        _body('lib/src/features/live/presentation/live_room_screen.dart'),
        contains('streamComposerGate('),
      );
    });
  });

  group('a new session starts clean', () {
    test('account B does not inherit account A\'s lock, seq or realtime stop',
        () async {
      // Account A: write-banned at seq 500, then the channel authorization is refused for a ban.
      await BanService.onEvent(_writeApplied(500));
      BanService.isAuthBanRefusal(DioException(
        requestOptions: RequestOptions(),
        response: Response(
            requestOptions: RequestOptions(),
            statusCode: 403,
            data: {'code': BanNotice.code}),
      ));
      expect(PartialBan.writeLocked.value, isTrue);
      expect(BanService.lastSeq, 500);
      expect(BanService.realtimeStopped, isTrue);

      // What reset() and logout now run first.
      BanService.clear();

      expect(PartialBan.writeLocked.value, isFalse);
      expect(PartialBan.isRestricted('write'), isFalse);
      expect(BanService.lastSeq, 0);
      expect(BanService.realtimeStopped, isFalse);

      // Account B's first event has a LOWER seq than A's last: it must be handled.
      await BanService.onEvent(_writeApplied(7));
      expect(PartialBan.writeLocked.value, isTrue);
    });

    test('DependencyInjectionService.reset() clears ban state before anything',
        () {
      final src =
          _body('lib/src/core/services/dependency_injection_service.dart');
      // reset() delegates to the lifecycle runner, which runs this rebuild.
      expect(src, contains('rebuild: _teardownAndRebuild'));
      final start =
          src.indexOf('static Future<void> _teardownAndRebuild() async {');
      expect(start, greaterThan(-1));
      final body = src.substring(start, src.indexOf('static Future<void>', start + 10));
      final clear = body.indexOf('BanService.clear();');
      expect(clear, greaterThan(-1), reason: 'reset must clear the ban state');
      expect(clear, lessThan(body.indexOf('await _stopRealtime();')),
          reason: 'cleared before the realtime client is torn down');
    });

    test('the regular logout in settings clears it', () {
      final src =
          _body('lib/src/features/setting/presentation/settings_screen.dart');
      final at = src.indexOf('if (state is LogOutSuccess) {');
      expect(at, greaterThan(-1));
      expect(src.substring(at, at + 200), contains('BanService.clear();'));
    });
  });

  group('a 501 is not a ban on the token path', () {
    DioException refusal(int status, Object? body) => DioException(
          requestOptions: RequestOptions(path: '/centrifugo/token'),
          response: Response(
            requestOptions: RequestOptions(path: '/centrifugo/token'),
            statusCode: status,
            data: body,
          ),
        );

    test('a bare 501 (e.g. from a proxy) leaves the realtime client running',
        () {
      expect(BanService.isAuthBanRefusal(refusal(501, null)), isFalse);
      expect(BanService.isAuthBanRefusal(refusal(501, '<html>Not Impl</html>')),
          isFalse);
      expect(BanService.realtimeStopped, isFalse);
    });

    test('the explicit 403 user_banned still stops it', () {
      expect(
        BanService.isAuthBanRefusal(
          refusal(403, {'code': 'user_banned', 'ban': _ban()}),
        ),
        isTrue,
      );
      expect(BanService.realtimeStopped, isTrue);
    });
  });
}
