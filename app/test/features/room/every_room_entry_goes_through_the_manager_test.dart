import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

/// THERE IS ONE DOOR INTO A ROOM, AND IT IS THE MANAGER.
///
/// `RoomStateManager.navigateToRoom` does four things at the end of a successful
/// entry that NOTHING else does: it records which room we are in, starts the
/// native keep-alive, makes the screen PiP-eligible, and takes the screen
/// wakelock.
///
/// Three surfaces pushed the room route themselves and skipped all four:
///   * `room_handler_screen`  — deep links, shared-room chat cards, notifications
///   * `create_room_page`     — the AUDIO branch after creating your own room
///   * the "restore a minimized room" block, copy-pasted into
///     `open_shared_room`, `show_lucky_banner_widget` and `yallow_banner_widget`
///
/// `onRoomEntered` was written for exactly them — its own doc comment says "For
/// video rooms that bypass navigateToRoom()" — and had ZERO callers. Dead API,
/// live bug.
///
/// One bypass breaks six things at once, which is why nobody connected them:
///   * no wakelock          -> the screen locks itself while you sit in the room
///   * `isInRoom` false     -> `emojie_widget` computes `isOnSeat` as
///                             `(... ?? false) || isInVideoRoom` and decides you
///                             are not allowed emojis: 631 loaded emojis render
///                             as "no emojis"
///   * no keep-alive        -> no background audio, no quit_room on app kill
///   * not PiP-eligible     -> no floating window
///   * no lucky-gift sound
///   * `exitRoom` returns early on a null `_currentRoomId` -> leaving a room
///     runs NO cleanup at all, which is how a session is orphaned
///
/// Enter the same room from the room list instead and all six are fine. That is
/// the whole "first time broken, second time fine" shape of it.
///
/// Locked here: new paths cannot quietly do it again. The room routes may be
/// pushed from ONE file, and the entry registration lives in that push.
void main() {
  // onRoomEntered/onRoomExited talk to two native channels; the test
  // binding answers them instead of failing on an uninitialised binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  const manager = 'lib/src/features/room/room_state_manager.dart';

  /// Every `Navigator.pushNamed(...)` whose arguments name a room route.
  final roomPush = RegExp(
    r'Navigator\.pushNamed\s*\([^;]{0,400}?Routes\.(roomScreen|liveRoomScreen)',
    dotAll: true,
  );

  List<File> libDartFiles() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('only the manager pushes a room route', () {
    final offenders = <String>[];
    for (final file in libDartFiles()) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == manager) continue;
      if (roomPush.hasMatch(file.readAsStringSync())) offenders.add(path);
    }

    expect(offenders, isEmpty,
        reason: 'these push a room screen without registering the entry, so '
            'the app believes it is not in a room: no wakelock, no keep-alive, '
            'no emoji tabs, and no cleanup on the way out. Go through '
            'RoomStateManager (pushRoomScreen / reopenCurrentRoom) instead');
  });

  test('the entry door is wired, not dead', () {
    // `onRoomEntered` shipped with a doc comment saying it was for the
    // flows that bypass navigateToRoom, and not one caller. Whichever way
    // in a flow uses — the door itself, or pushRoomScreen which opens it —
    // something outside the manager must be calling it.
    final callers = <String>[];
    for (final file in libDartFiles()) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == manager) continue;
      final source = file.readAsStringSync();
      if (source.contains('onRoomEntered') ||
          source.contains('pushRoomScreen')) {
        callers.add(path);
      }
    }

    expect(callers, isNotEmpty,
        reason: 'an entry hook with no callers is how the bypass survived — '
            'wire it or delete it, but do not leave it looking wired');
  });

  test('every wakelock release outside the manager asks whether we are in a room',
      () {
    final offenders = <String>[];
    for (final file in libDartFiles()) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == manager) continue;
      final source = file.readAsStringSync();
      var index = source.indexOf('WakelockPlus.disable()');
      while (index != -1) {
        // The guard sits within a few lines above the call in every site that
        // has one; take a generous window so formatting cannot fool it.
        final from = index - 400 < 0 ? 0 : index - 400;
        final window = source.substring(from, index);
        // the guard is the neutral core question "is any session open" (the reels and the games know no room), or the room's own flag
        if (!window.contains('isInRoom') && !window.contains("'inRoom'") && !window.contains('ActiveSessions.any')) {
          offenders.add('$path @${source.substring(0, index).split('\n').length}');
        }
        index = source.indexOf('WakelockPlus.disable()', index + 1);
      }
    }

    expect(offenders, isEmpty,
        reason: 'a reel player letting go of the wakelock while the user is '
            'inside a room puts the screen to sleep on them — three of the '
            'four release sites already ask, so all four must');
  });

  group('a room entered outside navigateToRoom is still a room', () {
    late _FakeWakelock wakelock;

    setUp(() {
      wakelock = _FakeWakelock();
      // WakelockPlus caches the platform instance at library load, so the
      // interface setter alone would never be seen — hence the package's own
      // @visibleForTesting override.
      WakelockPlusPlatformInterface.instance = wakelock;
      wakelockPlusPlatformInstance = wakelock;
      RoomStateManager().onRoomExited();
    });

    tearDown(() => RoomStateManager().onRoomExited());

    test('it registers the room', () {
      RoomStateManager().onRoomEntered(4242, false);

      expect(RoomStateManager().isInRoom, isTrue);
      expect(RoomStateManager().currentRoomId, 4242);
    });

    test('it takes the screen wakelock', () async {
      RoomStateManager().onRoomEntered(4242, false);
      await Future<void>.delayed(Duration.zero);

      expect(wakelock.isEnabled, isTrue,
          reason: 'the screen must not sleep while the user is inside a room, '
              'whichever door they came in through');
    });

    test('leaving gives the wakelock back', () async {
      RoomStateManager().onRoomEntered(4242, false);
      await Future<void>.delayed(Duration.zero);
      RoomStateManager().onRoomExited();
      await Future<void>.delayed(Duration.zero);

      expect(wakelock.isEnabled, isFalse);
      expect(RoomStateManager().isInRoom, isFalse);
    });

    test('a live room reads as a video room, so the emoji sheet opens', () {
      RoomStateManager().onRoomEntered(4242, true);

      expect(RoomStateManager().isInVideoRoom, isTrue,
          reason: 'emojie_widget gates its tabs on this; false here is what '
              'rendered 631 loaded emojis as "no emojis"');
    });
  });
}

class _FakeWakelock extends WakelockPlusPlatformInterface {
  bool isEnabled = false;

  @override
  Future<void> toggle({required bool enable}) async => isEnabled = enable;

  @override
  Future<bool> get enabled async => isEnabled;
}
