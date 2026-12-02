// The name the room owner sees on each mode's card of the mode picker (owner order 11-16): Chat, Majlis, Stage, CP, Date, Party, Cinema.
//
// The seat-mode entries gave the kit no `displayName`, so the card read `mode.id.tr()` (the bare number). Each addon now names its own mode
// (a text of the app, translated from the addon's own app file), and the picker shows it unless the app owner typed a name in the panel.
import 'package:flutter/material.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/choose_mode_room.dart';
import 'package:general/src/features/room/room_mode_meta.dart';
import 'package:general/src/features/room/room_panel.dart';
import 'package:general/src/features/room_cinema/room_cinema_places.dart';
import 'package:general/src/features/room_mode_12/room_mode_12_entry.dart';
import 'package:general/src/features/room_mode_22/room_mode_22_entry.dart';
import 'package:general/src/features/room_mode_star20/room_mode_star20_entry.dart';
import 'package:general/src/features/room_mode_star30/room_mode_star30_entry.dart';
import 'package:general/src/features/room_mode_star40/room_mode_star40_entry.dart';
import 'package:general/src/features/room_mode_8/room_mode_8_entry.dart';
import 'package:general/src/features/room_mode_cp/room_mode_cp_entry.dart';
import 'package:general/src/features/room_mode_date/room_mode_date_entry.dart';
import 'package:general/src/features/room_mode_party/room_mode_party_entry.dart';

Future<void> _pump(WidgetTester tester, Widget card) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 160, height: 200, child: card))),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => RoomPanel.modeMeta = const {});

  final entries = <String, (InternalSlot<UTDRoomMode Function(RoomSeatModeKit)>, String)>{
    'Arab Majlis': (roomMode8Entry, '8'),
    '12 Seats': (roomMode12Entry, '2'),
    '22 Seats': (roomMode22Entry, '7'),
    'CP': (roomModeCpEntry, '9'),
    'Date': (roomModeDateEntry, '6'),
    '16 Seats': (roomModePartyEntry, '1'),
    '20 Seats': (roomModeStar20Entry, '10'),
    '30 Seats': (roomModeStar30Entry, '11'),
    '40 Seats': (roomModeStar40Entry, '12'),
  };

  for (final e in entries.entries) {
    testWidgets('the card of mode ${e.value.$2} is named ${e.key}', (tester) async {
      final mode = e.value.$1.builder(const RoomSeatModeKit());
      expect(mode.id, e.value.$2);
      expect(mode.displayName, e.key);
      RoomPanel.modeMeta = const {};
      await _pump(tester, RoomModeCard(mode: mode, isSelected: false, onTap: () {}));
      expect(find.text(e.key), findsOneWidget);
    });

    testWidgets('a name the app owner typed for mode ${e.value.$2} still wins', (tester) async {
      final mode = e.value.$1.builder(const RoomSeatModeKit());
      RoomPanel.modeMeta = RoomModeMeta.mapFromJson([
        {'id': e.value.$2, 'name': 'Typed'},
      ]);
      await _pump(tester, RoomModeCard(mode: mode, isSelected: false, onTap: () {}));
      expect(find.text('Typed'), findsOneWidget);
      expect(find.text(e.key), findsNothing);
    });
  }

  testWidgets('the cinema card is named Cinema', (tester) async {
    RoomPanel.modeMeta = const {};
    await _pump(tester, CinemaModeCard(isSelected: false, onTap: () {}));
    expect(find.text('Cinema'), findsOneWidget);
  });
}
