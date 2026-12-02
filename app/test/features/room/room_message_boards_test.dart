import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/live_session.dart';
import 'package:general/src/features/room/engine/room_message_boards.dart';

class _Live extends Fake implements LiveSession {
  _Live(this.active);
  final bool active;
  @override
  bool get isActive => active;
}

Route<String> _route(String tag) => PageRouteBuilder<String>(
      settings: RouteSettings(name: tag),
      pageBuilder: (_, __, ___) => const SizedBox(),
    );

/// app (@mention in a live): the button that writes in "this room" asks the port,
/// which hands back the board of the room the viewer is really in.
void main() {
  setUp(() {
    RoomMessageBoards.clear();
    LiveSessions.provide(_Live(false));
  });
  tearDown(() {
    RoomMessageBoards.clear();
    LiveSessions.clear();
  });

  test('in an audio room the audio board opens, with the mention', () {
    String? seen;
    RoomMessageBoards.provideAudio(({mention}) {
      seen = mention;
      return _route('audio');
    });
    RoomMessageBoards.provideLive(({mention}) => _route('live'));

    final r = RoomMessageBoards.route(mention: '@Sara');

    expect(r?.settings.name, 'audio');
    expect(seen, '@Sara');
  });

  test('while a live is held the live board opens, with the mention', () {
    LiveSessions.provide(_Live(true));
    String? seen;
    RoomMessageBoards.provideAudio(({mention}) => _route('audio'));
    RoomMessageBoards.provideLive(({mention}) {
      seen = mention;
      return _route('live');
    });

    final r = RoomMessageBoards.route(mention: '@Sara');

    expect(r?.settings.name, 'live');
    expect(seen, '@Sara');
  });

  test('a live without its own board gets nothing, not the audio one', () {
    LiveSessions.provide(_Live(true));
    RoomMessageBoards.provideAudio(({mention}) => _route('audio'));
    expect(RoomMessageBoards.route(mention: '@x'), isNull);
  });

  test('nothing registered: no board', () {
    expect(RoomMessageBoards.route(), isNull);
  });

  test('registering again replaces; clear() removes both', () {
    RoomMessageBoards.provideAudio(({mention}) => _route('first'));
    RoomMessageBoards.provideAudio(({mention}) => _route('second'));
    expect(RoomMessageBoards.route()?.settings.name, 'second');
    RoomMessageBoards.clear();
    expect(RoomMessageBoards.route(), isNull);
  });

  test('the room registers its board and the profile buttons use the port', () {
    final module = File('lib/src/features/room/room_module.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(module.contains('RoomMessageBoards.provideAudio('), isTrue);
    for (final f in [
      'lib/src/features/room/presentation/component/profile/profile_body.dart',
      'lib/src/features/room/presentation/component/profile/new_profile_body.dart',
    ]) {
      final src = File(f).readAsStringSync();
      expect(src.contains('RoomMessageBoards.route('), isTrue, reason: f);
      expect(src.contains('AudioInRoomMessageInputBoard'), isFalse, reason: f);
    }
    final profile = File(
            'lib/src/features/room/presentation/component/profile/profile_body.dart')
        .readAsStringSync();
    expect(profile.contains('LiveSessions.current.isActive'), isTrue,
        reason: 'the @ button shows inside a live too');
  });
}
