// The pill a voice room's card draws reads the room's MODE name (owner table 11-16), through the real widget.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/presentation/room_card/room_stream_type_badge.dart';

import 'room_seat_modes_registration.dart';

Future<void> _pump(WidgetTester tester, RoomEntity room) async {
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: RoomStreamTypeBadge(room: room)))),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerRoomSeatModes);

  const cases = {'2': '12 Seats', '8': 'Arab Majlis', '5': 'Cinema', '3': '9 Seats'};
  for (final e in cases.entries) {
    testWidgets('the pill of a voice room of mode ${e.key} reads ${e.value}', (tester) async {
      await _pump(tester, RoomEntity(mode: e.key, streamType: 'voice'));
      expect(find.text(e.value), findsOneWidget);
      expect(find.text('Party'), findsNothing);
    });
  }

  testWidgets('a broadcast keeps Live', (tester) async {
    await _pump(tester, const RoomEntity(mode: '2', streamType: 'live'));
    expect(find.text('Live'), findsOneWidget);
  });
}
