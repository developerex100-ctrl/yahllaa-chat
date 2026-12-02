// Owner rule 11-29: a kick tells the person its minutes, a ban says he is banned. The engine's `_banned` carries `expires_at` for a timed
// ban and none for a ban without an end; the room says it in the user's language (the kit's own dialog says only "until <time>").
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/engine_state/room_ban_notice.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

void main() {
  final now = DateTime.utc(2026, 11, 29, 10, 0, 0);
  UTDBanNotice kickEnding(Duration left) => UTDBanNotice.fromData({'expires_at': now.add(left).toIso8601String()});

  test('a timed ban is a kick: its minutes are what is left of it, rounded up, at least one', () {
    expect(RoomBanNotice.minutesLeft(kickEnding(const Duration(minutes: 10)), now), 10);
    expect(RoomBanNotice.minutesLeft(kickEnding(const Duration(minutes: 9, seconds: 30)), now), 10);
    expect(RoomBanNotice.minutesLeft(kickEnding(const Duration(seconds: 5)), now), 1);
    expect(RoomBanNotice.minutesLeft(kickEnding(const Duration(hours: 24)), now), 1440);
  });

  test('a ban without an end has no minutes', () {
    expect(RoomBanNotice.minutesLeft(UTDBanNotice.fromData({'reason': 'x'}), now), isNull);
  });

  test('the kick says its minutes and the ban says banned: two different texts', () {
    expect(RoomBanNotice.messageOf(kickEnding(const Duration(minutes: 7)), now), 'You were kicked from this room for 7 minutes');
    expect(RoomBanNotice.messageOf(UTDBanNotice.fromData({}), now), RoomStrings.bannedFromRoom);
    expect(RoomBanNotice.messageOf(const UTDBanNotice.fromTokenForbidden(), now), RoomStrings.bannedFromRoom);
  });

  test('a removal without a ban keeps the plain kicked text, and the account signed in elsewhere is the kit\'s own', () {
    expect(RoomBanNotice.messageOf(const UTDBanNotice.fromRemoved(), now), RoomStrings.kickedFromRoomTitle);
    expect(RoomBanNotice.messageOf(const UTDBanNotice.fromKicked('signed_in_elsewhere'), now), isNull);
  });

  test('install takes over onBanned and hands the sign-in-elsewhere notice back to the kit', () {
    final controller = UTDRoomController(tokenProvider: (_) async => throw UnimplementedError());
    final seen = <UTDBanNotice>[];
    controller.onBanned = seen.add;
    final kits = controller.onBanned;

    RoomBanNotice.install(controller);

    expect(identical(controller.onBanned, kits), isFalse, reason: 'the room has its own handler now');
    const elsewhere = UTDBanNotice.fromKicked('signed_in_elsewhere');
    controller.onBanned!(elsewhere);
    expect(seen, [elsewhere]);
    controller.onBanned = null;
  });

  test('the room screen installs it when the kit hands over the controller', () {
    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync();
    expect(RegExp(r'^\s*RoomBanNotice\.install\(controller\);', multiLine: true).hasMatch(screen), isTrue, reason: 'a commented-out call is not the call');
  });

  test('the banned list unbans in the engine and in the room own block list, and shows the minutes a kick has left', () {
    final page = File('lib/src/features/room/presentation/banned_users/view/banned_users_page.dart').readAsStringSync();
    expect(page, contains('controller.unbanUser('));
    expect(RegExp(r'^\s*if \(ok\) await _liftRoomList\(user\);', multiLine: true).hasMatch(page), isTrue);
    expect(page, contains('RoomEndPoints.removeBlock'));
    expect(page, contains('RoomStrings.minutesLeft'));
    expect(File('lib/src/features/room/room_end_points.dart').readAsStringSync(), contains('/rooms/remove-block'));
  });
}
