import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_strings.dart';

import 'ranking_server_fake.dart';
import '../../support/panel_colors_fixture.dart';

/// The header of the ranking screens (the title, the back arrow, the tab row, the period pills) is written in the over-picture ink (`fixedDarkText`) over the board's REAL
/// picture, and it has to read there: 4.5:1 for the tabs and the pills, 3:1 for the title (large) and the arrow (not text). The designer
/// measured it on the pictures: the title was 1.76 on the gold of the wealth board and 1.4 on the Room hall, the tabs 1.1 to 2.
///
/// Measured on what is PAINTED, with the real pictures decoded and the real fonts: the screen is drawn into an image, and for each label
/// the backdrop is every pixel of its box that is not the white of the ink or within 3 pixels of it; the worst of those (the lightest) is
/// what the white has to stand against.
const _boards = [
  RankingStrings.wealth,
  RankingStrings.charm,
  RankingStrings.games,
  RankingStrings.lucky,
];

class _Picture {
  _Picture(this.width, this.height, this.data);
  final int width, height;
  final ByteData data;

  Color at(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  }
}

/// The picture is drawn this many times bigger than the screen: the strokes of an 18-point label are 1.5 logical pixels, which at 1:1 never
/// reach the full white of the ink, so the ink could not be told from its edge.
const _scale = 3.0;

/// White ink over its backdrop: the ratio against the lightest pixel of [rect] (logical pixels) that is not the ink or within 2 logical pixels
/// of it; null when nothing else is there.
double? _worstWhiteOn(_Picture pic, Rect rect, Color inkColor, {double tolerance = 0.04}) {
  final r0 = inkColor.r - tolerance, g0 = inkColor.g - tolerance, b0 = inkColor.b - tolerance;
  final x0 = (rect.left * _scale).floor().clamp(0, pic.width - 1), x1 = (rect.right * _scale).ceil().clamp(1, pic.width);
  final y0 = (rect.top * _scale).floor().clamp(0, pic.height - 1), y1 = (rect.bottom * _scale).ceil().clamp(1, pic.height);
  final w = x1 - x0, h = y1 - y0;
  const reach = 6;
  final ink = List.generate(h, (_) => List.filled(w, false));
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = pic.at(x0 + x, y0 + y);
      ink[y][x] = c.r >= r0 && c.g >= g0 && c.b >= b0;
    }
  }
  // beside the ink: dilated along the row, then along the column
  final alongRow = List.generate(h, (_) => List.filled(w, false));
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!ink[y][x]) continue;
      for (var xx = (x - reach).clamp(0, w - 1); xx <= (x + reach).clamp(0, w - 1); xx++) {
        alongRow[y][xx] = true;
      }
    }
  }
  final near = List.generate(h, (_) => List.filled(w, false));
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!alongRow[y][x]) continue;
      for (var yy = (y - reach).clamp(0, h - 1); yy <= (y + reach).clamp(0, h - 1); yy++) {
        near[yy][x] = true;
      }
    }
  }
  var lightest = -1.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (near[y][x]) continue;
      final l = pic.at(x0 + x, y0 + y).computeLuminance();
      if (l > lightest) lightest = l;
    }
  }
  return lightest < 0 ? null : (inkColor.computeLuminance() + 0.05) / (lightest + 0.05);
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

/// Every picture the ranking screens can draw.
final List<String> _pictures = [
  for (final f in Directory('lib/src/features/ranking/assets').listSync(recursive: true).whereType<File>())
    if (RegExp(r'\.(png|webp|jpe?g)$', caseSensitive: false).hasMatch(f.path)) f.path.replaceAll('\\', '/'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_header_pictures').path);

  const arial = 'C:/Windows/Fonts/arial.ttf';
  const icons = 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf';
  final haveFonts = File(arial).existsSync() && File(icons).existsSync();

  setUpAll(() async {
    if (!haveFonts) return;
    await _font('AppFont', arial);
    await _font('Roboto', arial);
    await _font('MaterialIcons', icons);
  });

  late RankingServerAdapter server;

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

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final context = tester.element(find.byType(Scaffold).first);
    await tester.runAsync(() => Future.wait([for (final p in _pictures) precacheImage(AssetImage(p), context)]));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> check(WidgetTester tester, {required String skin, required String id, required bool dark}) async {
    // nightblue (a dark page in the light look, whose `onDark` is #7891BA) is only in the kit's identities fixture.
    final roles = id == 'nightblue'
        ? (jsonDecode(File('test/core/ui/fixtures/identities.json').readAsStringSync()) as Map<String, dynamic>)['nightblue'] as Map<String, dynamic>
        : jsonDecode(File(id == 'bundled' ? panelColorsFixturePath : '${identityDir.path}/$id.json').readAsStringSync()) as Map<String, dynamic>;
    PanelColors.install({'version': id, 'light': roles['light'], 'dark': roles['dark']});
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(400, 900),
          builder: (_, __) => AppLook(
            builder: (context, l) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: l.theme,
              darkTheme: l.theme,
              themeMode: l.themeMode,
              home: const RankScreen(initialIndex: 1),
            ),
          ),
        ),
      ),
    );
    await settle(tester);

    final failures = <String>[];
    var measured = 0;
    for (final board in _boards) {
      await tester.tap(find.text(board.tr()).first);
      await settle(tester);
      final picture = (await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: _scale);
        return _Picture(image.width, image.height, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
      }))!;
      final labels = <String, (Finder, double)>{
        'title': (find.text(RankingStrings.ranking.tr()).first, 3.0),
        'back arrow': (find.byType(BackChevron).first, 3.0),
        for (final b in _boards) 'tab "$b"': (find.text(b.tr()).first, 4.5),
        for (final p in [RankingStrings.daily, RankingStrings.weekly, RankingStrings.monthly]) 'pill "$p"': (find.text(p.tr()).first, 4.5),
      };
      if (skin == 'new') {
        // The podium's names, written in the same over-picture ink on the banners (fixed art: red, orange, blue).
        for (final n in ['Layan', 'Dana', 'Rami']) {
          if (find.text(n).evaluate().isNotEmpty) labels['podium "$n"'] = (find.text(n).first, 4.5);
        }
      }
      for (final l in labels.entries) {
        // the kit's idle tab (onMedia) is the ink at 90%: its strokes are not the full white, so they are told from the backdrop at a wider tolerance
        final ratio = _worstWhiteOn(picture, tester.getRect(l.value.$1), AppRole.fixedDarkText, tolerance: l.key.startsWith('tab') || l.key.startsWith('pill') ? 0.14 : 0.04);
        if (ratio == null) continue;
        measured++;
        if (ratio < l.value.$2) failures.add('$board board, ${l.key}: ${ratio.toStringAsFixed(2)} (needs ${l.value.$2})');
      }
    }
    expect(measured, greaterThan(_boards.length * 6), reason: 'the labels were found and measured');
    expect(failures, isEmpty, reason: '${failures.length} of $measured:\n${failures.take(16).join('\n')}');
  }

  final skip = haveFonts ? null : 'needs the Windows Arial and the Flutter Material icon font (the screenshot tool uses them too)';

  for (final dark in [false, true]) {
    testWidgets('new skin, bundled colours, ${dark ? 'dark' : 'light'}: the header reads over the real picture of every board', (tester) async {
      await check(tester, skin: 'new', id: 'bundled', dark: dark);
    }, skip: skip != null);
  }
  for (final dark in [false, true]) {
    testWidgets('new skin, nightblue, ${dark ? 'dark' : 'light'}: the header and the podium names read over the real picture of every board', (tester) async {
      await check(tester, skin: 'new', id: 'nightblue', dark: dark);
    }, skip: skip != null);
  }
}
