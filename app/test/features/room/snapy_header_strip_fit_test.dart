import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice;
import 'package:general/src/features/room/home_looks/mico/mico_header_bar.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_backdrop.dart';
import 'package:general/src/features/room/home_looks/snapy/snapy_header_bar.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:hive/hive.dart';

// The V-One home header at the phone widths people own (360, 390, 412 dp), left to right and right to left, the text at 1.0 and 1.3: every tab word is whole inside the strip and a tap on it
// moves the tab. The region ("Global") and the two actions beside the strip must not leave the words cut (the strip ended at x=256 of 390 and "For You" sat at 268, outside it).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    final loader = FontLoader('AppFont');
    for (final w in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(Future.value(ByteData.view(File('assets/fonts/app/NotoSans-$w.ttf').readAsBytesSync().buffer)));
    }
    await loader.load();
    tmp = await Directory.systemTemp.createTemp('appgo_snapy_strip');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  setUp(() {
    registerThemePalettes();
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'snapy'});
    homeActions.clear();
    // what the live and ranking features put in the header: the start-live glyph in its 24 and the ranking trophy in its own 48 button
    homeActions.register(HomeAction(id: 'start_live_broadcast', order: 10, placement: HomeActionPlacement.pageHeader, builder: (_) => const SizedBox(width: 36, height: 44)));
    homeActions.register(HomeAction(id: 'ranking', order: 20, builder: (_) => const SizedBox(width: 48, height: 48)));
  });
  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    homeActions.clear();
    AppFeatures.reset();
  });

  // the strip of the V-One home: Following, Party, Explore (the owner's reference has these three; Live is not a tab)
  const labels = ['Following', 'For You', 'Explore'];

  for (final width in [360.0, 390.0, 412.0]) {
    for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('every tab is whole and tappable at ${width.toInt()}dp, ${dir.name}, text x$scale', (tester) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final controller = TabController(length: labels.length, vsync: tester);
          addTearDown(controller.dispose);
          await tester.pumpWidget(ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(
              theme: ThemeData(fontFamily: 'AppFont'),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: Directionality(textDirection: dir, child: child!),
              ),
              home: HomeTabLabels(
                labels: labels,
                child: Scaffold(body: SnapyBackdrop(child: SafeArea(child: SnapyHeaderBar(controller: controller)))),
              ),
            ),
          ));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          final strip = tester.getRect(find.byType(MicoTabStrip));
          // "Global" is in the row of the tabs (the reference), whole on the screen, and the strip ends where it begins
          final region = tester.getRect(find.byKey(const ValueKey('snapy_region')));
          final tabsRow = tester.getRect(find.byKey(const ValueKey('mico_tab_0')));
          expect(region.center.dy, closeTo(tabsRow.center.dy, 16), reason: 'Global is on the row of the tabs: $region vs $tabsRow');
          expect(region.left, greaterThanOrEqualTo(-0.5));
          expect(region.right, lessThanOrEqualTo(width + 0.5));
          final roomy = scale == 1.0;
          // beside Global and the actions all three words are whole inside the strip, at 360 and 390 too (the owner's reference)
          for (var i = 0; i < labels.length && roomy; i++) {
            final word = tester.getRect(find.byKey(ValueKey('mico_tab_$i')));
            expect(word.left, greaterThanOrEqualTo(strip.left - 0.5), reason: '"${labels[i]}" starts inside the strip $strip, is at $word');
            expect(word.right, lessThanOrEqualTo(strip.right + 0.5), reason: '"${labels[i]}" ends inside the strip $strip, is at $word');
          }
          for (var i = labels.length - 1; i >= 0; i--) {
            // a narrow phone or a big text may not hold all four at once: the strip scrolls, and the word is whole once it is scrolled to
            await tester.ensureVisible(find.byKey(ValueKey('mico_tab_$i')));
            await tester.pumpAndSettle();
            final word = tester.getRect(find.byKey(ValueKey('mico_tab_$i')));
            expect(word.left, greaterThanOrEqualTo(strip.left - 0.5));
            expect(word.right, lessThanOrEqualTo(strip.right + 0.5));
            await tester.tap(find.byKey(ValueKey('mico_tab_$i')));
            await tester.pumpAndSettle();
            expect(controller.index, i, reason: 'a tap on "${labels[i]}" moves the tab');
          }
        });
      }
    }
  }
}
