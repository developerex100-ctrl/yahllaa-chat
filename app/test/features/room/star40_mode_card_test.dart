// The mode picker's card of Star 40 (8 seats in a row) on a 360 wide phone: its rows of dots stay inside the card, whatever their number.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/choose_mode_room.dart';
import 'package:general/src/features/room_mode_8/room_mode_8_entry.dart';
import 'package:general/src/features/room_mode_party/room_mode_party_entry.dart';
import 'package:general/src/features/room_mode_star20/room_mode_star20_entry.dart';
import 'package:general/src/features/room_mode_star30/room_mode_star30_entry.dart';
import 'package:general/src/features/room_mode_star40/room_mode_star40_entry.dart';

Future<void> _pump(WidgetTester tester, Widget card) async {
  tester.view.physicalSize = const Size(360 * 3, 800 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(360, 800),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: card))),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final modes = {
    'Star 40 (8 in a row)': roomModeStar40Entry,
    'Star 30 (6 in a row)': roomModeStar30Entry,
    'Star 20 (5 in a row)': roomModeStar20Entry,
    '16 Seats (4 in a row)': roomModePartyEntry,
    'Arab Majlis': roomMode8Entry,
  };

  for (final e in modes.entries) {
    testWidgets('the card of ${e.key} on 360 keeps its rows of dots inside the card', (tester) async {
      final mode = e.value.builder(const RoomSeatModeKit());
      await _pump(tester, RoomModeCard(mode: mode, isSelected: false, onTap: () {}));
      final card = tester.getRect(find.byType(RoomModeCard));
      final rows = tester.getRect(find.byKey(const ValueKey('modeSeatRows')));
      expect(rows.left, greaterThanOrEqualTo(card.left - 0.01), reason: 'rows $rows card $card');
      expect(rows.right, lessThanOrEqualTo(card.right + 0.01), reason: 'rows $rows card $card');
      expect(rows.top, greaterThanOrEqualTo(card.top - 0.01));
      expect(rows.bottom, lessThanOrEqualTo(card.bottom + 0.01));
    });
  }

  testWidgets('the card of Star 40 draws all 40 dots', (tester) async {
    final mode = roomModeStar40Entry.builder(const RoomSeatModeKit());
    await _pump(tester, RoomModeCard(mode: mode, isSelected: false, onTap: () {}));
    final dots = find.descendant(of: find.byKey(const ValueKey('modeSeatRows')), matching: find.byType(Container));
    expect(dots, findsAtLeastNWidgets(40));
  });
}
