import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/ranking/presentation/home_cards/ranking_home_cards.dart';
import 'package:general/src/features/ranking/presentation/home_cards/srr_carousel_widget.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_strings.dart';

import 'ranking_server_fake.dart';
import '../../support/panel_colors_fixture.dart';
import '../../support/settle_cache_spaces.dart';

/// What the ranking shows on the home page is written over FIXED pictures: the three pictures of the stars carousel (pink, orange, green,
/// sky) and the pictures of the two ranking cards (blue, purple) are the same in the light and the dark look and in every identity, so
/// the ink over them cannot follow the look. The designer measured the dark look: the carousel titles in the page's light ink were 1.4 to
/// 2.6:1 on the pictures, and the cards' white captions 3.4:1 around the letters (4.1 to 4.4 on average).
///
/// Measured on what is PAINTED, with the real pictures decoded and the app's real font: the home is drawn into an image, the ink of a
/// caption is read from the paragraph that paints it, and what the ink stands against is every pixel of the caption's box that is not the
/// ink and not within 2 pixels of it (the edge of a letter blends the two). Each of those is a contrast ratio against the ink; the MEDIAN
/// of them has to be 4.5:1 and the mean of the worst tenth 3:1 (the picture has bright streaks; one of them is not a caption nobody can read).
const _scale = 3.0;

/// A pixel is the ink when every channel is this close to the ink's own.
const _tolerance = 0.05;

/// The letters' edges blend ink and backdrop: pixels this close to an ink pixel (3 per logical pixel) are neither.
const _reach = 6;

class _Picture {
  _Picture(this.width, this.height, this.data);
  final int width, height;
  final ByteData data;

  Color at(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  }
}

({double median, double worstTenth, int backdrop})? _around(_Picture pic, Rect rect, Color ink) {
  final x0 = (rect.left * _scale).floor().clamp(0, pic.width - 1), x1 = (rect.right * _scale).ceil().clamp(1, pic.width);
  final y0 = (rect.top * _scale).floor().clamp(0, pic.height - 1), y1 = (rect.bottom * _scale).ceil().clamp(1, pic.height);
  final w = x1 - x0, h = y1 - y0;
  final isInk = List.generate(h, (_) => List.filled(w, false));
  var inks = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = pic.at(x0 + x, y0 + y);
      if ((c.r - ink.r).abs() <= _tolerance && (c.g - ink.g).abs() <= _tolerance && (c.b - ink.b).abs() <= _tolerance) {
        isInk[y][x] = true;
        inks++;
      }
    }
  }
  if (inks == 0) return null;
  // beside the ink: dilated along the row, then along the column
  final alongRow = List.generate(h, (_) => List.filled(w, false));
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!isInk[y][x]) continue;
      for (var xx = (x - _reach).clamp(0, w - 1); xx <= (x + _reach).clamp(0, w - 1); xx++) {
        alongRow[y][xx] = true;
      }
    }
  }
  final near = List.generate(h, (_) => List.filled(w, false));
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!alongRow[y][x]) continue;
      for (var yy = (y - _reach).clamp(0, h - 1); yy <= (y + _reach).clamp(0, h - 1); yy++) {
        near[yy][x] = true;
      }
    }
  }
  final li = ink.computeLuminance();
  final ratios = <double>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (near[y][x]) continue;
      final lb = pic.at(x0 + x, y0 + y).computeLuminance();
      ratios.add(((li > lb ? li : lb) + 0.05) / ((li > lb ? lb : li) + 0.05));
    }
  }
  if (ratios.isEmpty) return null;
  ratios.sort();
  final tenth = ratios.take((ratios.length / 10).ceil());
  return (median: ratios[ratios.length ~/ 2], worstTenth: tenth.reduce((a, b) => a + b) / tenth.length, backdrop: ratios.length);
}

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(Future.value(ByteData.view(File(path).readAsBytesSync().buffer)));
  }
  await loader.load();
}

/// Every picture the ranking screens can draw.
final List<String> _pictures = [
  for (final f in Directory('lib/src/features/ranking/assets').listSync(recursive: true).whereType<File>())
    if (RegExp(r'\.(png|webp|jpe?g)$', caseSensitive: false).hasMatch(f.path)) f.path.replaceAll('\\', '/'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;
  late RankingServerAdapter server;

  setUpAll(() async {
    // The app's own font (pubspec.yaml: AppFont is NotoSans), not a font of this machine.
    final noto = ['Regular', 'Medium', 'Bold'].map((w) => 'assets/fonts/app/NotoSans-$w.ttf').toList();
    await _font('AppFont', noto);
    await _font('Roboto', noto);
    hiveDir = Directory.systemTemp.createTempSync('ranking_home_pictures_hive_');
    Hive.init(hiveDir.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await settleCacheSpaces();
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {
      // The temp folder is the OS's to clean.
    }
  });

  setUp(() async {
    server = RankingServerAdapter()
      ..topUsers = {
        'sender': ['', '', ''],
        'receiver': ['', '', ''],
        'room': ['', '', ''],
        'top_cp': <dynamic>[],
        'top_gamer': <dynamic>[],
      };
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    RankingModule().registerDependencies(di);
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    await di.reset();
    Places.clear();
  });

  final identityDir = Directory('E:/New projects/_ops/qa/panel-colors/six');

  Future<_Picture> shot(WidgetTester tester, GlobalKey key) async {
    return (await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _scale);
      return _Picture(image.width, image.height, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
    }))!;
  }

  Future<void> frames(WidgetTester tester, int n) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // The carousel slides on by itself every 5 s (a slide takes 0.6 s), whenever its own clock says: frame by frame until [title] is the page
  // in the middle, then the rest of the slide. The next slide is then 4 s away, so nothing moves while the page is measured.
  Future<void> slideTo(WidgetTester tester, String title) async {
    for (var i = 0; i < 200; i++) {
      final at = find.text(title);
      if (at.evaluate().isNotEmpty && (tester.getCenter(at).dx - 200).abs() < 2) break;
      await tester.pump(const Duration(milliseconds: 50));
    }
    await frames(tester, 3);
  }

  Future<void> check(WidgetTester tester, {required String id, required bool dark, required bool rtl}) async {
    final roles = jsonDecode(
      File(id == 'bundled' ? panelColorsFixturePath : '${identityDir.path}/$id.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    PanelColors.install({'version': id, 'light': roles['light'], 'dark': roles['dark']});
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    // A write to the box is real file IO: it only completes off the test clock.
    await tester.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en'));
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => AppLook(
          builder: (context, l) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: l.theme,
            darkTheme: l.theme,
            themeMode: l.themeMode,
            builder: (ctx, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
            home: Scaffold(
              body: RepaintBoundary(
                key: key,
                child: const Column(children: [SizedBox(height: 60), RankingHomeCards(), SizedBox(height: 24), SRRCarouselWidget()]),
              ),
            ),
          ),
        ),
      ),
    );
    di<FetchTopUserImageBloc>().add(const FetchTopUserImageEvent());
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final context = tester.element(find.byType(Scaffold).first);
    await tester.runAsync(() => Future.wait([for (final p in _pictures) precacheImage(AssetImage(p), context)]));
    await frames(tester, 4);

    final where = '$id, ${dark ? 'dark' : 'light'}, ${rtl ? 'right to left' : 'left to right'}';
    final failures = <String>[];
    var measured = 0;

    void measure(_Picture picture, WidgetTester tester, String what, String text) {
      final finder = find.text(text);
      expect(finder, findsOneWidget, reason: '$where: "$text" is on the screen');
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      final ink = paragraph.text.style!.color!;
      expect(ink.a, 1.0, reason: '$where: the ink of "$text" is solid');
      final seen = _around(picture, tester.getRect(finder), ink);
      if (seen == null) {
        failures.add('$where, $what "$text": no ink pixel found in its box');
        return;
      }
      measured++;
      if (seen.median < 4.5 || seen.worstTenth < 3.0) {
        failures.add(
          '$where, $what "$text": median ${seen.median.toStringAsFixed(2)} (needs 4.5), '
          'worst tenth ${seen.worstTenth.toStringAsFixed(2)} (needs 3), ink ${ink.toARGB32().toRadixString(16)}',
        );
      }
    }

    // The two ranking cards.
    var picture = await shot(tester, key);
    measure(picture, tester, 'card', RankingStrings.wealthRankings);
    measure(picture, tester, 'card', RankingStrings.charmRankings);

    // The three pages of the carousel, one after the other: the page in the middle is the one measured.
    final stars = [RankingStrings.charmStar, RankingStrings.wealthStar, RankingStrings.gameStar];
    for (var page = 0; page < stars.length; page++) {
      await slideTo(tester, stars[page]);
      expect(
        tester.getCenter(find.text(stars[page])).dx,
        closeTo(200, 12),
        reason: '$where: the page "${stars[page]}" is the one in the middle',
      );
      picture = await shot(tester, key);
      measure(picture, tester, 'carousel', stars[page]);
    }

    expect(measured, 5, reason: '$where: the two captions and the three titles were found and measured');
    expect(failures, isEmpty, reason: '${failures.length} of $measured:\n${failures.join('\n')}');
  }

  // The bundled colours are in the repository; the designer's other identities are files of this team's machines.
  for (final id in ['bundled', 'red', 'yellow_cream']) {
    final missing = id != 'bundled' && !File('${identityDir.path}/$id.json').existsSync();
    for (final dark in [false, true]) {
      testWidgets('$id, ${dark ? 'dark' : 'light'}: the home cards and the carousel read over their pictures', (tester) async {
        await check(tester, id: id, dark: dark, rtl: false);
      }, skip: missing);
    }
  }

  testWidgets('right to left: the caption sits on the other side of the mirrored picture and reads there too', (tester) async {
    await check(tester, id: 'bundled', dark: true, rtl: true);
  });
}
