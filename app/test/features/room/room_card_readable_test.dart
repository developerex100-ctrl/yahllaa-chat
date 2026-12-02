// The classic room card: the name, how many are in the room and the country are all there, readable, and none sits on another.
//
// The owner, verbatim: "many details are not visible, like the room name and the number of people in the room". On the card with the
// podium frame the visitors count sat in the top corner under the frame's TOP ribbon, and the name was light text on a gradient too weak to
// read on a pale picture.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_scrim.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/new_room_card_widget.dart';
import 'package:hive/hive.dart';

const _room = RoomEntity(
  id: 1,
  roomId: 'r-1',
  name: 'Chill Lounge',
  visitorsCount: 42,
  cover: '',
  roomDescription: 'come and talk',
  country: CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG'),
  agency: AgencyEntity(id: 3, name: 'Falcon'),
  streamType: 'audio',
  ownerName: 'Mona',
  ownerImage: '',
  roomLevelImage: '',
);

Future<void> _pump(WidgetTester tester, Widget card, {TextDirection direction = TextDirection.ltr}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: Scaffold(body: Center(child: SizedBox(width: 180, height: 240, child: card))),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_room_card_readable');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  for (final podium in [false, true]) {
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      testWidgets('name and people count share one small strip, the flag is at the top, none on a podium card (podium frame: $podium, $direction)', (tester) async {
        await _pump(tester, NewRoomCardWidget(roomEntity: _room, isShowSVGA: podium, rank: podium ? 1 : null), direction: direction);

        final card = tester.getRect(find.byType(NewRoomCardWidget));
        final name = tester.getRect(find.byKey(const ValueKey('room_card_name')));
        final people = tester.getRect(find.byKey(const ValueKey('room_card_people')));
        final flagFinder = find.byWidgetPredicate((w) => w is PlaceView && w.place == 'user.flag');
        // the classic home's three podium cards (TOP1-3) draw no country flag; every other card keeps it
        expect(flagFinder, podium ? findsNothing : findsOneWidget);
        final flag = podium ? null : tester.getRect(flagFinder);
        final strip = tester.getRect(find.byType(RoomCardScrim));

        expect(find.text('42'), findsOneWidget, reason: 'how many are in the room');
        expect(find.text('Chill Lounge'), findsOneWidget, reason: 'the name');

        // the name and the count live in the lower half, on the small strip of dark; the flag is at the top
        for (final r in [name, people]) {
          expect(r.top, greaterThan(card.top + card.height * 0.5));
          expect(r.top, greaterThanOrEqualTo(strip.top), reason: 'on the strip');
        }
        if (flag != null) expect(flag.bottom, lessThan(card.top + card.height * 0.25), reason: 'the flag is at the top');
        expect(strip.height, lessThan(card.height * 0.3), reason: 'the dark is a small strip, not a third of the card');
        expect(name.overlaps(people), isFalse, reason: 'the name does not sit on the people count');
        expect((name.center.dy - people.center.dy).abs(), lessThan(8), reason: 'one line');
        expect(
          direction == TextDirection.ltr ? people.left >= name.right - 1 : people.right <= name.left + 1,
          isTrue,
          reason: 'the name at one side, the count at the other',
        );
        for (final r in [name, people, if (flag != null) flag]) {
          expect(card.contains(r.topLeft) && card.contains(r.bottomRight), isTrue, reason: 'inside the card');
        }
      });
    }
  }
}
