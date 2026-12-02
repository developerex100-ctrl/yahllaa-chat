// The room card as each client that wears an old look draws it today (default, naqi, asri, zujaji), recorded BEFORE the card
// moves into the rooms feature as a look. Taken on the parent: the move must leave every one of these pictures as it is, byte for byte
// (zero tolerance), so a move that changes a pixel fails here and not on a customer's phone.
//
// One picture per client x light/dark x left-to-right/right-to-left. Each holds the same room in four tiles: the real grid tile of a
// 360 and a 390 wide phone (165 and 180 wide), at text scale 1.0 and 1.3. The font is a real one (Noto Sans from the assets), the
// colours are the panel fixture of test/support, the images are not fetched (cover, level and avatar are empty).
//
// The pictures are made on the machine class that runs them (flutter test --update-goldens writes them): a different platform draws
// text a little differently, so regenerate them there before trusting a difference.
import 'package:visibility_detector/visibility_detector.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:general/src/features/room/room_visitors_looks.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/room_card_body.dart';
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
  passwordStatus: true,
  isPK: true,
  badges: {'lucky_box'},
  streamType: 'audio',
  ownerName: 'Mona',
  ownerImage: '',
  roomLevelImage: '',
);

/// The client that wears the look, and the card its home draws.
final Map<String, Widget Function()> _clients = {
  'default': () => const RoomCardBody(data: _room),
  'naqi': () => const RoomsCard(roomEntity: _room),
  'asri': () => const RoomsCard(roomEntity: _room),
  'zujaji': () => const RoomsCard(roomEntity: _room),
};

/// The look each client's card is chosen through now (`voice_rooms.card`); none is the classic card.
const Map<String, String?> _cardLooks = {'default': null, 'naqi': null, 'asri': roomsCardFlat, 'zujaji': roomsCardGlass};

/// The visitors counter naqi wore (the pill).
const Map<String, String?> _visitorsLooks = {'naqi': roomsVisitorsPill};

/// The tile is as tall as the card needs: 260 at text scale 1.0 and 340 at 1.3 (a 240 / 300 tile makes the cards of today overflow by 6 to 16 px: a defect of the grid tile height, not recorded here).
final Map<double, double> _tileHeights = {1.0: 260, 1.3: 340};
const List<double> _tileWidths = [165, 180]; // (360 - 30) / 2 and (390 - 30) / 2
const List<double> _scales = [1.0, 1.3];
const double _gap = 12;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_room_card_golden');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    lookRegistry.clear();
    registerRoomCardLooks();
    registerRoomVisitorsLooks();
  });

  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
  });

  for (final client in _clients.entries) {
    for (final look in ['light', 'dark']) {
      for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
        final name = '${client.key}_${look}_${dir == TextDirection.ltr ? 'ltr' : 'rtl'}';
        testWidgets('golden: the $name room card', (tester) async {
          await tester.runAsync(() async {
            final font = FontLoader('AppFont')
              ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
              ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
              ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
            await font.load();
          });
          // A card that overflows its box today (a narrow tile, a large text scale) draws the overflow stripes into the picture. That is
          // part of what is recorded: it is written beside the picture and compared with it, so the move neither hides nor adds one.
          final overflows = <String>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (details) {
            final text = details.exceptionAsString();
            if (text.contains('overflowed')) {
              overflows.add(text.split('\n').first);
              return;
            }
            previous?.call(details);
          };
          addTearDown(() => FlutterError.onError = previous);
          Look.apply({
            if (_cardLooks[client.key] != null) roomsCardPoint: _cardLooks[client.key]!,
            if (_visitorsLooks[client.key] != null) roomsVisitorsPoint: _visitorsLooks[client.key]!,
          });
          AppThemeMode.setForTest(look == 'dark' ? ThemeChoice.dark : ThemeChoice.light);

          final width = _tileWidths.fold<double>(0, (a, b) => a + b) + _gap * (_tileWidths.length + 2);
          final height = _tileHeights.values.fold<double>(0, (a, b) => a + b) + _gap * (_scales.length + 2);
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(fontFamily: 'AppFont'),
              home: Directionality(
                textDirection: dir,
                child: Scaffold(
                  body: RepaintBoundary(
                    key: const ValueKey('golden'),
                    child: Padding(
                      padding: const EdgeInsets.all(_gap),
                      child: Column(
                        children: [
                          for (final scale in _scales)
                            Padding(
                              padding: const EdgeInsets.only(bottom: _gap),
                              child: MediaQuery(
                                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                                child: Row(
                                  children: [
                                    for (final w in _tileWidths)
                                      Padding(
                                        padding: const EdgeInsets.only(right: _gap),
                                        child: SizedBox(width: w, height: _tileHeights[scale], child: client.value()),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump();
          // the flag and the small pictures decode on the platform thread: give them real time, so a picture does not depend on a test that ran before
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/room_card_$name.png'));
          final recorded = (overflows.toList()..sort()).join('\n');
          final file = File('test/features/room/goldens/room_card_$name.overflow.txt');
          if (autoUpdateGoldenFiles) {
            file.writeAsStringSync(recorded);
          } else {
            expect(recorded, file.existsSync() ? file.readAsStringSync().replaceAll('\r\n', '\n') : '', reason: 'the overflows of the $name card changed');
          }
        });
      }
    }
  }
}
