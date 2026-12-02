// A room card is the same promise in every theme.
//
// The owner's rule, verbatim: any badge that exists in one theme must exist in
// all four. The SHAPE is a theme's business — where the chip sits, what colour
// it is, whether the level badge is 28 or 34 wide. The CONTENT is not: the same
// room must offer the same set of facts on the default card, on Naqi, on
// Asri and on Zujaji.
//
// The four cards drifted because each one wrote its own badges next to its own
// chrome: Naqi had no lock and no PK (a locked room looked open), Zujaji had
// no country flag, the default card and Asri had no host avatar and no
// agency chip, and only Asri/Zujaji said whether a room was a live or a
// party. This test is the fence around that: it mounts ONE room in the four
// cards and demands the same set of elements out of all four.
//
// Translations are not loaded under test, so easy_localization returns the key
// — which IS the English text in this app.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:hive/hive.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_badges.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_widgets.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/room_card_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/new_room_card_widget.dart';
import 'package:general/src/features/room/home_looks/header_tabs/components/flat_room_card.dart';
import 'package:general/src/features/room/home_looks/chip_filters/components/glass_room_card.dart';

const _country = CountryRoomEntity(
  id: 64,
  name: 'Egypt',
  flag: '',
  phoneCode: '20',
  lang: 'ar',
  iso: 'EG',
);

RoomEntity _room({
  CountryRoomEntity? country = _country,
  AgencyEntity? agency = const AgencyEntity(id: 3, name: 'Falcon'),
  bool countryHidden = false,
  String levelImage = 'https://cdn.test/level7.png',
  String intro = 'come and talk',
}) => RoomEntity(
  id: 1,
  roomId: 'r-1',
  name: 'Chill Lounge',
  visitorsCount: 42,
  cover: '',
  roomDescription: intro,
  country: country,
  agency: agency,
  isCountryHidden: countryHidden,
  passwordStatus: true,
  isPK: true,
  badges: const {'lucky_box'},
  streamType: 'audio',
  ownerName: 'Mona',
  ownerImage: '',
  roomLevelImage: levelImage,
);

/// The four cards under test, keyed by the name that shows up in a failure.
Map<String, Widget> _cards(RoomEntity room) => {
  'default': RoomCardBody(data: room),
  'naqi': NewRoomCardWidget(roomEntity: room, isShowSVGA: false),
  'asri': FlatRoomCard(roomEntity: room),
  'zujaji': GlassRoomCard(roomEntity: room),
};

/// A real 2-column grid tile on a 390x844 phone: (390 - 30) / 2 wide.
const _tileWidth = 180.0;
const _tileHeight = 240.0;

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  TextDirection direction = TextDirection.ltr,
}) async {
  // Match the design size so ScreenUtil's .w/.h are 1:1 and the tile below is
  // the real tile — otherwise the default 800x600 test surface scales every
  // badge up by ~2x and the card "overflows" only in the test.
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder:
          (_, __) => MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: _tileWidth,
                    height: _tileHeight,
                    child: card,
                  ),
                ),
              ),
            ),
          ),
    ),
  );
  await tester.pump();
}

/// Present AND painted. A shared badge that self-hides is still in the tree as
/// a zero-sized box, so "is it there" has to mean "does it take space".
bool _shows(WidgetTester tester, Finder finder) {
  return finder.evaluate().any((element) {
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize) return false;
    return box.size.width > 0 && box.size.height > 0;
  });
}

/// The country flag of a room card is the profile's `user.flag` place (what the card hands it: the owner's iso, photo and hidden switch).
final Finder _flag = find.byWidgetPredicate((w) => w is PlaceView && w.place == 'user.flag');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  setUpAll(() async {
    registerUserCountryPlaces();
    // The cover/level/avatar images go through the Hive-backed asset cache.
    tmp = await Directory.systemTemp.createTemp('appgo_room_card_test');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  group('every theme shows the same set of facts about a room', () {
    // Each entry: the element, and the finder that proves it is on the card.
    final elements = <String, Finder>{
      'country flag': _flag,
      'agency chip': find.byType(RoomAgencyBadge),
      'host avatar': find.byType(RoomOwnerAvatar),
      'live/party badge': find.byType(RoomStreamTypeBadge),
      'lock / PK / lucky box': find.byType(RoomCardBadges),
      'room description': find.byType(RoomDescriptionText),
      'room name': find.text('Chill Lounge'),
      'visitors count': find.text('42'),
    };

    for (final card in _cards(_room()).entries) {
      testWidgets('${card.key} card carries all of them', (tester) async {
        await _pump(tester, card.value);

        final missing = <String>[];
        elements.forEach((name, finder) {
          if (!_shows(tester, finder)) missing.add(name);
        });
        // The level badge's pixels come from a server image no unit test can
        // fetch, so here it is the slot that is asserted, not the paint.
        if (find.byType(RoomLevelBadge).evaluate().isEmpty) {
          missing.add('room level badge');
        }

        expect(
          missing,
          isEmpty,
          reason: 'the ${card.key} room card is missing: ${missing.join(', ')}',
        );
      });
    }
  });

  group('a room with nothing to say says nothing', () {
    // Absence has to be uniform too, otherwise "parity" just means every card
    // prints the same placeholders.
    final bare = _room(country: null, agency: null, levelImage: '', intro: '');

    for (final card in _cards(bare).entries) {
      testWidgets('${card.key} card hides the empty badges', (tester) async {
        await _pump(tester, card.value);

        expect(
          _shows(tester, _flag),
          isFalse,
          reason: '${card.key}: no country -> no flag box',
        );
        expect(
          _shows(tester, find.byType(RoomAgencyBadge)),
          isFalse,
          reason: '${card.key}: no agency -> no chip',
        );
        // Naqi used to print the translated "No Agency" placeholder here.
        expect(find.text('No Agency'), findsNothing);
        expect(
          _shows(tester, find.byType(RoomDescriptionText)),
          isFalse,
          reason: '${card.key}: no description -> no empty line',
        );
      });
    }

    testWidgets('a hidden country hides the flag on every card', (
      tester,
    ) async {
      for (final card in _cards(_room(countryHidden: true)).entries) {
        await _pump(tester, card.value);
        expect(
          _shows(tester, _flag),
          isFalse,
          reason: '${card.key}: room hides its country',
        );
      }
    });

    testWidgets('a country row that is only a placeholder shows no flag', (
      tester,
    ) async {
      const placeholder = CountryRoomEntity(
        id: 0,
        name: '',
        flag: '',
        phoneCode: '',
        lang: '',
      );
      for (final card in _cards(_room(country: placeholder)).entries) {
        await _pump(tester, card.value);
        expect(
          _shows(tester, _flag),
          isFalse,
          reason: '${card.key}: id 0 / no name / nothing renderable',
        );
      }
    });
  });

  group('room level badge failure rule', () {
    testWidgets('no level image collapses when the theme has no empty state', (
      tester,
    ) async {
      await _pump(tester, const RoomLevelBadge(levelImage: ''));
      expect(find.byType(Image), findsNothing);
      expect(find.text('Lv.1'), findsNothing);
    });

    testWidgets('no level image falls back to the theme pill when it has one', (
      tester,
    ) async {
      await _pump(
        tester,
        const RoomLevelBadge(levelImage: '', fallback: Text('Lv.1')),
      );
      expect(find.text('Lv.1'), findsOneWidget);
    });
  });

  group('a latin room name is not laid out right to left', () {
    // Asri pinned TextDirection.rtl + TextAlign.end on the name and the
    // description, so "Chill Lounge" rendered mirrored for the four live
    // clients. Direction belongs to the text, not to the card.
    testWidgets('asri leaves the name and description direction alone', (
      tester,
    ) async {
      await _pump(
        tester,
        FlatRoomCard(roomEntity: _room()),
        direction: TextDirection.rtl,
      );

      final name = tester.widget<Text>(find.text('Chill Lounge'));
      expect(name.textDirection, isNull);
      expect(name.textAlign, isNull);

      final intro = tester.widget<Text>(find.text('come and talk'));
      expect(intro.textDirection, isNull);
      expect(intro.textAlign, isNull);
    });
  });
}
