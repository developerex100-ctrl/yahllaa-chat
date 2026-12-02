import 'package:general/src/features/room/room_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/choose_mode_room.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

/// A ROOM MODE THE BUYER SWITCHED OFF MUST STOP BEING OFFERED.
///
/// Every server-side writer of `rooms.mode` now refuses a mode whose panel
/// switch (`settings.room_mode_{id}`) is closed. The in-room picker is the one
/// door that gate cannot cover: tapping a card calls
/// `seatController.setupSeats(...)`, which the kit posts straight to the UTD
/// Stream engine — our backend never sees it. Filtering the list the host picks
/// from is therefore the whole enforcement, not a cosmetic nicety.
///
/// Two rules carry the risk and are locked here:
///
///  * An EMPTY/absent `active_mode` means "everything is allowed". Missing has
///    always meant zero in this payload, and that reading is exactly what made
///    the old four-mode flags come out "all off" on every install. A client
///    whose server predates the switch sends no key at all — it must keep all
///    ten modes, not lose them.
///  * OWNER DECISION: a closed mode is hidden EVEN WHEN THE ROOM IS RUNNING ON
///    IT. Nobody is dropped off the mic and the room is not converted behind
///    anyone's back — it keeps running until someone inside picks from the
///    picker or the room empties. The picker just opens with the DEFAULT
///    marked ([effectiveModeId]) instead of a card that is no longer there.
void main() {
  UTDRoomMode mode(String id) => UTDRoomMode(
        id: id,
        seatCount: 9,
        rows: const [
          [0],
        ],
      );

  // The ids the app registers, minus 5 (cinema), which the picker renders as
  // its own card — the same list `ChooseModeRoom` hands the filter.
  final registry = ['3', '2', '1', '8', '6', '7', '9'].map(mode).toList();

  List<String> idsFor(List<int> enabled) {
    RoomPanel.activeModes = enabled;
    return visibleRoomModes(registry).map((m) => m.id).toList();
  }

  tearDown(() => RoomPanel.activeModes = []);

  group('picker offers only the modes the panel left open', () {
    test('an empty enabled list is no restriction, not a total blackout', () {
      expect(idsFor(const []), registry.map((m) => m.id).toList());
    });

    test('a partial list offers exactly those modes', () {
      expect(idsFor(const [3, 6, 9]), ['3', '6', '9']);
    });

    test('a closed mode is hidden even while the room is running on it', () {
      // 7 ("22") is closed and the room is in it right now: it still goes.
      RoomPanel.activeModes = const [3, 6];
      expect(visibleRoomModes(registry).map((m) => m.id), ['3', '6']);
    });

    test('an id nobody registers is ignored, not rendered or fatal', () {
      expect(idsFor(const [3, 99]), ['3']);
    });

    test('a mode id that is not a number never sneaks through a closed list',
        () {
      RoomPanel.activeModes = const [3];
      expect(
        visibleRoomModes([mode('3'), mode('pk')]).map((m) => m.id),
        ['3'],
      );
    });
  });

  group('effectiveModeId — what the picker marks as selected', () {
    test('the room mode itself while it is still open', () {
      RoomPanel.activeModes = const [3, 6, 7];
      expect(effectiveModeId(visibleRoomModes(registry), '7'), '7');
    });

    test('with no restriction at all it is always the room mode', () {
      RoomPanel.activeModes = [];
      expect(effectiveModeId(visibleRoomModes(registry), '9'), '9');
    });

    test('a room on a CLOSED mode opens on the default layout, not on it', () {
      RoomPanel.activeModes = const [3, 6];
      final visible = visibleRoomModes(registry);
      expect(effectiveModeId(visible, '7'), '3');
      expect(visible.map((m) => m.id), isNot(contains('7')));
    });

    test('falls back to 0 when 3 is not among the offered modes', () {
      RoomPanel.activeModes = const [0, 6];
      expect(
        effectiveModeId(visibleRoomModes([mode('6'), mode('0')]), '7'),
        '0',
      );
    });

    test('otherwise the first offered mode', () {
      RoomPanel.activeModes = const [6, 9];
      expect(effectiveModeId(visibleRoomModes(registry), '7'), '6');
    });

    test('nothing offered at all: the current id, and no card matches it', () {
      RoomPanel.activeModes = const [999];
      expect(effectiveModeId(visibleRoomModes(registry), '7'), '7');
      expect(visibleRoomModes(registry), isEmpty);
    });
  });

  group('RoomPanel.isModeEnabled', () {
    test('empty list allows everything, including ids off the registry', () {
      RoomPanel.activeModes = [];
      for (final id in ['0', '4', '5', '9', 'nonsense']) {
        expect(RoomPanel.isModeEnabled(id), isTrue, reason: id);
      }
    });

    test('a populated list allows only its members', () {
      RoomPanel.activeModes = const [0, 5];
      expect(RoomPanel.isModeEnabled('0'), isTrue);
      expect(RoomPanel.isModeEnabled('5'), isTrue);
      expect(RoomPanel.isModeEnabled('9'), isFalse);
    });
  });
}
