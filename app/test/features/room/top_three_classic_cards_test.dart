// The three podium cards of the classic home (TOP1, TOP2, TOP3): no country flag on them, the room's medals in a row of their own right above
// the name on no background, and the dark strip behind the name as tall with medals as without. The ordinary cards keep their flag.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/app_settings/remote_icons.dart';
import 'package:general/src/core/ui/app_feature_icon.dart';
import 'package:general/src/core/ui/app_svg_icon.dart';
import 'package:general/src/core/widgets/image_widget.dart';
import 'package:general/src/features/room/home_looks/home_looks.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/room_visitors_looks.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_flame.dart';
import 'package:general/src/features/room/presentation/room_card/visitors_count.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/new_room_card_widget.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/room_card_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/top_three_room_body.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_medals.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_rules.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_scrim.dart';
import 'package:hive/hive.dart';


const _screen = Size(400, 900);

RoomEntity _room({List<String>? medals}) => RoomEntity(
      id: 1,
      roomId: 'r-1',
      name: 'Chill Lounge',
      visitorsCount: 42,
      cover: '',
      country: const CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG'),
      streamType: 'audio',
      achievementImages: medals,
    );

Future<void> _pump(WidgetTester tester, Widget child, TextDirection dir) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: _screen,
    builder: (_, __) => MaterialApp(
      home: Directionality(textDirection: dir, child: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 400, height: 288, child: child)))),
    ),
  ));
  await tester.pump();
}

Widget _top(List<String>? medals) => TopThreeLayout(rooms: [_room(medals: medals), _room(medals: medals), _room(medals: medals)], isLoaded: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late String previousPath;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_top3_classic');
    Hive.init(tmp.path);
    previousPath = EndPoints.androidPath;
    EndPoints.androidPath = tmp.path;
  });
  tearDownAll(() async {
    EndPoints.androidPath = previousPath;
    await Hive.close();
  });
  setUp(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    lookRegistry.clear();
  });
  tearDown(() => Look.reset());

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    testWidgets('the three podium cards draw no flag, ${dir.name}', (tester) async {
      await _pump(tester, _top(null), dir);
      expect(find.byType(TopThreeRoomCard), findsNWidgets(3));
      expect(find.byWidgetPredicate((w) => w is PlaceView && w.place == 'user.flag'), findsNothing);
    });

    testWidgets('medals sit in their own row above the name, outside the strip, ${dir.name}', (tester) async {
      await _pump(tester, _top(['a.png', 'b.png']), dir);
      for (var place = 1; place <= 3; place++) {
        final card = find.byWidgetPredicate((w) => w is TopThreeRoomCard && w.place == place);
        final medals = tester.getRect(find.descendant(of: card, matching: find.byType(RoomCardMedals)));
        final strip = tester.getRect(find.descendant(of: card, matching: find.byType(RoomCardScrim)));
        final name = tester.getRect(find.byKey(ValueKey('top_three_name_$place')));
        expect(medals.bottom, lessThanOrEqualTo(strip.top + 0.5), reason: 'place $place: the medals are above the strip');
        expect(medals.bottom, lessThanOrEqualTo(name.top), reason: 'place $place: the medals are above the name');
      }
    });

    testWidgets('the strip is as tall with medals as without, and a card without medals has no row, ${dir.name}', (tester) async {
      Future<Map<int, double>> heights(List<String>? medals) async {
        await _pump(tester, _top(medals), dir);
        return {
          for (var p = 1; p <= 3; p++)
            p: tester.getSize(find.descendant(of: find.byWidgetPredicate((w) => w is TopThreeRoomCard && w.place == p), matching: find.byType(RoomCardScrim))).height,
        };
      }

      final without = await heights(null);
      expect(find.byType(RoomCardMedals), findsNothing);
      final withMedals = await heights(['a.png', 'b.png']);
      expect(withMedals, without);
    });
  }

  testWidgets('the ordinary classic cards keep their flag; the framed ones do not', (tester) async {
    bool flag() => find.byWidgetPredicate((w) => w is PlaceView && w.place == 'user.flag').evaluate().isNotEmpty;
    await _pump(tester, NewRoomCardWidget(roomEntity: _room(), isShowSVGA: false), TextDirection.ltr);
    expect(flag(), isTrue);
    await _pump(tester, NewRoomCardWidget(roomEntity: _room(), isShowSVGA: true, rank: 4), TextDirection.ltr);
    expect(flag(), isTrue);
    await _pump(tester, RoomCardBody(data: _room(), rank: 9), TextDirection.ltr);
    expect(flag(), isTrue);
    await _pump(tester, NewRoomCardWidget(roomEntity: _room(), isShowSVGA: true, rank: 1), TextDirection.ltr);
    expect(flag(), isFalse);
    await _pump(tester, RoomCardBody(data: _room(), isShowSVGA: true, rank: 2), TextDirection.ltr);
    expect(flag(), isFalse);
    expect(RoomCardRules.showFlag(rank: 3, isShowSVGA: true), isFalse);
    expect(RoomCardRules.showFlag(rank: 3), isTrue);
  });

  group('the icon before the visitors count (classic)', () {
    bool wave() => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == RoomAssets.soundWave).evaluate().isNotEmpty;
    Finder eye() => find.byType(RoomCardFlame);

    testWidgets('the podium cards: a flame, not the sound wave', (tester) async {
      await _pump(tester, _top(null), TextDirection.ltr);
      expect(eye(), findsNWidgets(3));
      expect(wave(), isFalse);
    });

    testWidgets('an ordinary card and the list card: a flame, not the sound wave', (tester) async {
      await _pump(tester, NewRoomCardWidget(roomEntity: _room(), isShowSVGA: false), TextDirection.ltr);
      expect(eye(), findsOneWidget);
      expect(wave(), isFalse);
      await _pump(tester, const VisitorsCount(count: '5'), TextDirection.ltr);
      expect(eye(), findsOneWidget);
      expect(wave(), isFalse);
      await _pump(tester, const VisitorsCount(count: '5', isList: true), TextDirection.ltr);
      expect(eye(), findsOneWidget);
      expect(wave(), isFalse);
    });

    testWidgets('the pill look keeps its own icon, no flame', (tester) async {
      registerRoomVisitorsLooks();
      Look.apply({roomsVisitorsPoint: roomsVisitorsPill});
      await _pump(tester, _top(null), TextDirection.ltr);
      expect(eye(), findsNothing);
      expect(find.byWidgetPredicate((w) => w is ImageWidget && w.image == RoomAssets.icStartLive), findsNWidgets(3), reason: 'the three podium cards draw the pill icon');
    });

    testWidgets('classic draws no pill icon', (tester) async {
      await _pump(tester, _top(null), TextDirection.ltr);
      expect(find.byWidgetPredicate((w) => w is ImageWidget && w.image == RoomAssets.icStartLive), findsNothing);
    });

    testWidgets('the admin can swap it: an uploaded picture replaces the flame', (tester) async {
      AppFeatureIcon.uploadBuilder = (url, size, fit, onLoaded) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onLoaded());
        return SizedBox(key: ValueKey('uploaded_$url'), width: size, height: size);
      };
      addTearDown(() => AppFeatureIcon.uploadBuilder = null);
      RemoteIcons.keepOnDevice = false;
      addTearDown(() {
        RemoteIcons.apply({'app_icons': <String, String>{}});
        RemoteIcons.keepOnDevice = true;
      });
      expect(visitorsIconKey, 'voice_rooms.card.visitors');
      RemoteIcons.apply({'app_icons': {'voice_rooms.card.visitors': 'https://x/visitors.png'}, 'icons_version': 1});
      await _pump(tester, const VisitorsCount(count: '5', isTop: true), TextDirection.ltr);
      await tester.pump();
      expect(find.byKey(const ValueKey('uploaded_https://x/visitors.png')), findsOneWidget);
    });

    group('the flame moves only while it is seen and motion is allowed', () {
      Future<void> draw(WidgetTester tester, {bool reduce = false, double top = 0}) async {
        tester.view.physicalSize = _screen;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MediaQuery(
          data: MediaQueryData(size: _screen, disableAnimations: reduce),
          child: MaterialApp(home: Directionality(textDirection: TextDirection.ltr, child: Stack(children: [Positioned(top: top, left: 0, child: const RoomCardFlame())]))),
        ));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }

      testWidgets('on screen it loops', (tester) async {
        await draw(tester);
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('with reduced motion it stands still', (tester) async {
        await draw(tester, reduce: true);
        expect(tester.hasRunningAnimations, isFalse);
      });

      testWidgets('it starts seen and loops, stops when scrolled off, loops again when scrolled back', (tester) async {
        tester.view.physicalSize = _screen;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        // the flame is at the foot of a tall page; the page starts scrolled to it
        await tester.pumpWidget(MaterialApp(
          home: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(controller: scroll, child: const Column(children: [SizedBox(height: 3000), RoomCardFlame()])),
          ),
        ));
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isTrue, reason: 'seen: it loops');

        scroll.jumpTo(0);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isFalse, reason: 'scrolled off the screen: it stands still');

        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isTrue, reason: 'back on the screen: it loops again');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('a page that is not the current one (tickers off) stops it', (tester) async {
        Widget page(bool active) => MaterialApp(
              home: Directionality(
                textDirection: TextDirection.ltr,
                child: TickerMode(enabled: active, child: const Align(alignment: Alignment.topLeft, child: RoomCardFlame())),
              ),
            );
        await tester.pumpWidget(page(true));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pumpWidget(page(false));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isFalse);
        await tester.pumpWidget(page(true));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('a room opened over the home stops it; back on the home it loops again', (tester) async {
        tester.view.physicalSize = _screen;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final nav = GlobalKey<NavigatorState>();
        await tester.pumpWidget(MaterialApp(
          navigatorKey: nav,
          home: const Directionality(textDirection: TextDirection.ltr, child: Scaffold(body: Align(alignment: Alignment.topLeft, child: RoomCardFlame()))),
        ));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isTrue);

        nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('the room'))));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isFalse, reason: 'the home is under the room: the flame stands still');

        nav.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isTrue, reason: 'back on the home it loops');
        await tester.pumpWidget(const SizedBox());
      });
    });

    for (final home in [roomsHomeStickyTabs, roomsHomeHeaderTabs, roomsHomeChipFilters, roomsHomeMico]) {
      testWidgets('another theme ($home) keeps the sound wave and its flags: the flame and the flag-less podium are the classic home', (tester) async {
        Look.apply({roomsHomePoint: home});
        bool flag() => find.byWidgetPredicate((w) => w is PlaceView && w.place == 'user.flag').evaluate().isNotEmpty;
        await _pump(tester, const VisitorsCount(count: '5', isTop: true), TextDirection.ltr);
        expect(eye(), findsNothing);
        expect(wave(), isTrue);
        await _pump(tester, const VisitorsCount(count: '5'), TextDirection.ltr);
        expect(eye(), findsNothing);
        expect(wave(), isTrue);
        await _pump(tester, NewRoomCardWidget(roomEntity: _room(), isShowSVGA: true, rank: 1), TextDirection.ltr);
        expect(flag(), isTrue);
        await _pump(tester, RoomCardBody(data: _room(), isShowSVGA: true, rank: 2), TextDirection.ltr);
        expect(flag(), isTrue);
        expect(RoomCardRules.showFlag(rank: 3, isShowSVGA: true), isTrue);
      });
    }
  });
}
