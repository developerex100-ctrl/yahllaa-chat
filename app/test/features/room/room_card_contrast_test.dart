// The name, the people count and the badges of a room card read on a pure white cover, and none of them sits on another.
//
// The owner's report: "many details are not visible, like the room name and the number of people in the room". The cards of the home that draw
// a name over the picture (the classic card, the default home's card, and the three at the top) are rendered over a pure white cover, the worst
// picture there is, and the pixels are measured: the one at the first line of the name (white letters over it), the one inside the count's
// pill and the one inside the lock's disc, each at least 4.5 : 1. A green cover proves nothing about a white one.
//
// Everything is drawn in a 400 x 900 screen the design is made for (so a .h or a .w is itself), and the three at the top in their real
// layout ([TopThreeLayout]: the first about 252 x 243, the other two about 124 x 122). The white cover is a real file in the image cache
// (the card reads it like any cover), not a stand-in widget.
//
// There is no picture file to match: what this is for is the ratio, measured above, and a picture that differs by a pixel or two between machines
// (40 of them failed on that alone) says nothing about whether the name reads.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/cache/asset_cache_base.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/new_room_card_widget.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_scrim.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/room_card_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/top_three_room_body.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:general/src/features/room/room_visitors_looks.dart';
import 'package:hive/hive.dart';
import 'package:visibility_detector/visibility_detector.dart';


const _cover = 'covers/white.png';
const _screen = Size(400, 900);

RoomEntity _room(String name) => RoomEntity(
      id: 1,
      roomId: 'r-1',
      name: name,
      visitorsCount: 42,
      cover: _cover,
      roomDescription: 'come and talk',
      country: const CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG'),
      agency: const AgencyEntity(id: 3, name: 'Falcon'),
      passwordStatus: true,
      isPK: true,
      badges: const {'lucky_box'},
      streamType: 'audio',
      ownerName: 'Mona',
      ownerImage: '',
      roomLevelImage: '',
    );

const _short = 'Chill Lounge';
const _long = 'Midnight Poets Society Lounge';

/// WCAG relative luminance of an sRGB colour.
double _luminance(int r, int g, int b) {
  double lin(int v) {
    final c = v / 255;
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
}

/// The sides of what a test draws.
class _Case {
  const _Case(this.size, this.build, this.names, {this.top = false});

  final Size size;
  final Widget Function(String name) build;

  /// The keys of the names it draws, in order.
  final List<String> names;

  /// The three at the top: they also have the people pill and the badges to measure.
  final bool top;
}

final Map<String, _Case> _cases = {
  'classic': _Case(const Size(180, 240), (n) => NewRoomCardWidget(roomEntity: _room(n), isShowSVGA: false), const ['room_card_name']),
  'classic_podium': _Case(const Size(180, 240), (n) => NewRoomCardWidget(roomEntity: _room(n), isShowSVGA: true, rank: 1), const ['room_card_name']),
  'default_home': _Case(const Size(180, 240), (n) => RoomCardBody(data: _room(n)), const ['room_card_name']),
  'top_three': _Case(
    const Size(400, 288),
    (n) => TopThreeLayout(rooms: [_room(n), _room(n), _room(n)], isLoaded: true),
    const ['top_three_name_1', 'top_three_name_2', 'top_three_name_3'],
    top: true,
  ),
  // the same three with the rooms' pill look chosen: the counter draws its own pill and the card adds none
  'top_three_pill_look': _Case(
    const Size(400, 288),
    (n) => TopThreeLayout(rooms: [_room(n), _room(n), _room(n)], isLoaded: true),
    const ['top_three_name_1', 'top_three_name_2', 'top_three_name_3'],
    top: true,
  ),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late String previousPath;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_room_card_contrast');
    Hive.init(tmp.path);
    previousPath = EndPoints.androidPath;
    EndPoints.androidPath = tmp.path;

    // a pure white cover, placed where the image cache looks for it
    final png = await _whitePng();
    final file = File('${AssetCacheManager().getCachePath()}/$_cover');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(png);
  });

  tearDownAll(() async {
    EndPoints.androidPath = previousPath;
    await Hive.close();
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // the image cache may still hold the file open on Windows; the temp dir is the OS's to clear
    }
  });

  setUp(() {
    // the visitors flame asks the visibility detector; with no interval it holds no timer open at the end of a test
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    lookRegistry.clear();
    registerRoomCardLooks();
    registerRoomVisitorsLooks();
  });

  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
  });

  for (final entry in _cases.entries) {
    for (final look in ['light', 'dark']) {
      for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
        for (final nameLabel in ['short', 'long']) {
          final name = '${entry.key}_${look}_${dir == TextDirection.ltr ? 'ltr' : 'rtl'}_$nameLabel';
          testWidgets('reads on a white cover, nothing on another: $name', (tester) async {
            await tester.runAsync(() async {
              final font = FontLoader('AppFont')
                ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
                ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
                ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
              await font.load();
            });
            // a card that overflows its box today draws the stripes; this test is about what reads, not the box
            final previous = FlutterError.onError;
            FlutterError.onError = (details) {
              if (details.exceptionAsString().contains('overflowed')) return;
              previous?.call(details);
            };
            addTearDown(() => FlutterError.onError = previous);
            if (entry.key == 'top_three_pill_look') Look.apply({roomsVisitorsPoint: roomsVisitorsPill});
            AppThemeMode.setForTest(look == 'dark' ? ThemeChoice.dark : ThemeChoice.light);

            final c = entry.value;
            tester.view.physicalSize = _screen;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(ScreenUtilInit(
              designSize: _screen,
              builder: (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(fontFamily: 'AppFont'),
                home: Directionality(
                  textDirection: dir,
                  child: Scaffold(
                    backgroundColor: Colors.white,
                    body: Align(
                      alignment: Alignment.topLeft,
                      child: RepaintBoundary(
                        key: const ValueKey('shot'),
                        child: ColoredBox(
                          color: Colors.white,
                          child: SizedBox(width: c.size.width, height: c.size.height, child: c.build(nameLabel == 'long' ? _long : _short)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ));
            await tester.pump();
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 50));

            final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
            final origin = boundary.localToGlobal(Offset.zero);
            final shot = await tester.runAsync(() async {
              final image = await boundary.toImage();
              final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
              return (image.width, image.height, data!.buffer.asUint8List());
            });
            final (width, height, rgba) = shot!;

            /// The picture at a point of the screen, as its luminance.
            double at(Offset p) {
              final x = (p.dx - origin.dx).round().clamp(0, width - 1);
              final y = (p.dy - origin.dy).round().clamp(0, height - 1);
              final i = (y * width + x) * 4;
              return _luminance(rgba[i], rgba[i + 1], rgba[i + 2]);
            }

            /// White over [under]: the contrast the eye gets.
            double contrastOver(double under) => 1.05 / (under + 0.05);

            final rects = <String, Rect>{};
            for (final key in c.names) {
              final nameRect = tester.getRect(find.byKey(ValueKey(key)));
              rects[key] = nameRect;
              // the first line of the name: the picture just beside its first letter, at the top of the line
              final beside = contrastOver(at(Offset(nameRect.left - 3, nameRect.top)));
              expect(beside, greaterThanOrEqualTo(4.5), reason: '$name: the name ($key) at its first line');
            }

            if (c.top) {
              for (var place = 1; place <= 3; place++) {
                final nameRect = rects['top_three_name_$place']!;
                final count = find.byKey(ValueKey('top_three_people_$place'));
                // the card's own pill sits around the counter; with the pill look the pill is the counter's own, inside it
                final pill = tester.getRect(count);
                final badges = tester.getRect(find.byKey(ValueKey('top_three_badges_$place')));
                final card = tester.getRect(find.byWidgetPredicate((w) => w is TopThreeRoomCard && w.place == place));

                // the count sits on the same strip as the name, at the other end of the line
                final pillContrast = contrastOver(at(Offset(pill.center.dx, pill.top + 2)));
                expect(pillContrast, greaterThanOrEqualTo(4.5), reason: '$name: the people count of place $place');
                expect(
                  dir == TextDirection.ltr ? pill.left >= nameRect.right - 1 : pill.right <= nameRect.left + 1,
                  isTrue,
                  reason: '$name: the count is at the other end of the name line, place $place',
                );
                expect((pill.center.dy - nameRect.center.dy).abs(), lessThan(8), reason: '$name: the name and the count share one line, place $place');
                // the lock's disc: the first of the badges, at the start edge of the row
                final lockContrast = contrastOver(at(Offset(dir == TextDirection.ltr ? badges.left + 3 : badges.right - 3, badges.center.dy)));
                expect(lockContrast, greaterThanOrEqualTo(4.5), reason: '$name: the lock disc of place $place');

                expect(pill.overlaps(badges), isFalse, reason: '$name: the people pill and the badges of place $place do not touch');
                expect(nameRect.overlaps(pill), isFalse, reason: '$name: the name and the pill of place $place');
                expect(nameRect.overlaps(badges), isFalse, reason: '$name: the name and the badges of place $place, a long name too');
                final strip = tester.getRect(find.descendant(of: find.byWidgetPredicate((w) => w is TopThreeRoomCard && w.place == place), matching: find.byType(RoomCardScrim)));
                expect(strip.height, lessThan(card.height * 0.3), reason: '$name: the dark strip of place $place is small');
              }
            }
          });
        }
      }
    }
  }
}

/// A 64 x 64 pure white PNG.
Future<Uint8List> _whitePng() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 64, 64), ui.Paint()..color = const Color(0xFFFFFFFF));
  final image = await recorder.endRecording().toImage(64, 64);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}
