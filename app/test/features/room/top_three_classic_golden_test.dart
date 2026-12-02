// Goldens of the three podium cards of the classic home, English and Arabic: no flag, the medals in a row above the name, the strip as tall as
// it was. The covers and the medals are real pictures put in the image cache. The fonts are the golden fonts of the repo (loadGoldenFonts: NotoSans and the Noto Sans Arabic fixture), the same on every machine, so Arabic names are letters and not boxes on the Linux baseline.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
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
import 'package:general/src/features/room/presentation/home_rooms/view/top_three_room_body.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:general/src/features/room/room_visitors_looks.dart';
import 'package:hive/hive.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../support/golden_fonts.dart';


const _screen = Size(400, 900);

Future<Uint8List> _png(Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawCircle(const Offset(32, 32), 30, ui.Paint()..color = color);
  final image = await recorder.endRecording().toImage(64, 64);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

Future<Uint8List> _cover(Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 64, 64), ui.Paint()..color = color);
  final image = await recorder.endRecording().toImage(64, 64);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

RoomEntity _room(String name, String cover) => RoomEntity(
      id: 1,
      roomId: 'r-1',
      name: name,
      visitorsCount: 42,
      cover: cover,
      country: const CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG'),
      streamType: 'audio',
      achievementImages: const ['medals/m1.png', 'medals/m2.png', 'medals/m3.png'],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late String previousPath;

  setUpAll(() async {
    registerUserCountryPlaces();
    tmp = await Directory.systemTemp.createTemp('appgo_top3_golden');
    Hive.init(tmp.path);
    previousPath = EndPoints.androidPath;
    EndPoints.androidPath = tmp.path;
    final files = {
      'covers/c1.png': await _cover(const Color(0xFFE8C16A)),
      'covers/c2.png': await _cover(const Color(0xFF8FB8E8)),
      'covers/c3.png': await _cover(const Color(0xFFE88FA8)),
      'medals/m1.png': await _png(const Color(0xFFD4A017)),
      'medals/m2.png': await _png(const Color(0xFF3B82F6)),
      'medals/m3.png': await _png(const Color(0xFF22C55E)),
    };
    for (final e in files.entries) {
      final f = File('${AssetCacheManager().getCachePath()}/${e.key}');
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(e.value);
    }
  });
  tearDownAll(() async {
    EndPoints.androidPath = previousPath;
    await Hive.close();
  });
  setUp(() {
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

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    final ar = dir == TextDirection.rtl;
    testWidgets('classic podium cards golden ${dir.name}', (tester) async {
      await tester.runAsync(loadGoldenFonts);
      AppThemeMode.setForTest(ThemeChoice.light);
      tester.view.physicalSize = _screen;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final names = ar ? ['غرفة الأحلام الكبيرة', 'سهرة ليلى', 'سهرة الأصدقاء'] : ['Dream Lounge', 'Layla Night', 'Friends Night'];
      await tester.pumpWidget(ScreenUtilInit(
        designSize: _screen,
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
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
                    child: SizedBox(
                      width: 400,
                      height: 288,
                      child: TopThreeLayout(rooms: [for (var i = 0; i < 3; i++) _room(names[i], 'covers/c${i + 1}.png')], isLoaded: true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/top_three_classic_${ar ? 'ar' : 'en'}.png'));
    });
  }
}
