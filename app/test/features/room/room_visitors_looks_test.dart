import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/widgets/image_widget.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_flame.dart';
import 'package:general/src/features/room/presentation/room_card/visitors_count.dart';
import 'package:general/src/features/room/room_visitors_looks.dart';

// The visitors counter is the pill (a dark translucent chip with the live icon) when the look pill is chosen for voice_rooms.visitors, and the
// moving flame (the classic home's icon) with no background otherwise. The old carrier (AppRoomSpec.visitorCount, set by naqi) is gone.
void main() {
  setUp(() {
    // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    Look.reset();
    lookRegistry.clear();
    registerRoomVisitorsLooks();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: Center(child: VisitorsCount(count: '42', isList: true)))),
    ));
    await tester.pump();
  }

  test('the point and the id are the text the server declares; only pill chooses it', () {
    expect(roomsVisitorsPoint, 'voice_rooms.visitors');
    expect(roomsVisitorsPill, 'pill');
    Look.apply({'voice_rooms.visitors': 'pill'});
    expect(roomVisitorsPill, isTrue);
    for (final other in ['classic', 'zz_unknown']) {
      Look.apply({'voice_rooms.visitors': other});
      expect(roomVisitorsPill, isFalse, reason: other);
    }
    Look.apply({});
    expect(roomVisitorsPill, isFalse);
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.visitors').map((e) => e.look).toSet(), {'pill'});
  });

  testWidgets('classic: the moving flame, no pill; pill: the live icon in the pill; and it follows a change on screen', (tester) async {
    await pump(tester);
    expect(find.byType(ImageWidget), findsNothing);
    expect(find.byType(RoomCardFlame), findsOneWidget);
    Look.apply({'voice_rooms.visitors': 'pill'});
    await tester.pump();
    expect(find.byType(ImageWidget), findsOneWidget);
    expect(find.byType(RoomCardFlame), findsNothing);
    Look.apply({});
    await tester.pump();
    expect(find.byType(ImageWidget), findsNothing);
    expect(find.byType(RoomCardFlame), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
