// The top bar of the ranking page (both looks) is transparent on purpose: the page is drawn full-bleed over the ranking's own designed background (the stage,
// or the picture the admin uploaded for the open board), so a theme's header gradient is NOT painted on it and its ink is the art's fixed light ink, in the
// light and the dark mode and under a named theme alike. This is the exception to "every page wears the AppTopBar", kept and locked here.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/components/rank_header_scrim.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

import 'ranking_server_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_top_bar_art').path);
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter();
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
    RankingModule().registerDependencies(di);
  });
  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    await di.reset();
    Places.clear();
  });

  Future<void> open(WidgetTester tester, Widget screen, Brightness mode, String theme) async {
    Look.apply({themesPalettePoint: theme});
    AppThemeMode.setForTest(mode == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(400, 900), builder: (_, __) => MaterialApp(home: screen)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  final screens = <String, Widget Function()>{
    'unified': () => const RankScreen(initialIndex: 1),
    'classic': () => const OldRankScreen(initialIndex: 1),
  };

  // mico writes its header in white, which the art's own light ink also is, so a bar that took the theme's ink would pass under it: the others are
  // here because their ink is DARK in the light mode (read from the theme, not assumed), where the two differ.
  const themes = ['mico', 'naqi', 'zujaji', 'snapy'];

  test('the themes tried include one whose header ink differs from the art ink in the light mode (or the test could not tell a theme ink from the art ink)', () {
    lookRegistry.clear();
    registerThemePalettes();
    var differing = 0;
    for (final theme in themes) {
      Look.apply({themesPalettePoint: theme});
      AppThemeMode.setForTest(ThemeChoice.light);
      final paint = PageHeaderPaint.of(Brightness.light);
      if (paint != null && paint.ink != RankingColors.headerInk) differing++;
    }
    expect(differing, greaterThan(0));
  });

  for (final entry in screens.entries) {
    for (final mode in [Brightness.light, Brightness.dark]) {
      for (final theme in themes) {
        testWidgets('${entry.key} look, ${mode.name}, $theme: the bar is clear over the art, in the art own light ink, with its scrim, and no theme gradient', (tester) async {
          await open(tester, entry.value(), mode, theme);

          final bar = tester.widget<AppBar>(find.byType(AppBar));
          expect(bar.backgroundColor, Colors.transparent, reason: 'the picture reaches the top edge');
          expect(find.byKey(const ValueKey('page_header_fill')), findsNothing, reason: 'no theme header gradient is painted over the art');
          expect(tester.widget<BackChevron>(find.byType(BackChevron)).color, RankingColors.headerInk, reason: 'the arrow is the art fixed light ink, not the theme ink');
          expect(find.byType(RankHeaderScrim), findsOneWidget, reason: 'the scrim under the ink keeps it readable on any picture');
        });
      }
    }
  }
}
