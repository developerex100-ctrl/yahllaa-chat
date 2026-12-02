// The moments headers wear the theme header: the bar from AppBarWidget with no colour, the Send/Post pill and the details menu in the header's own ink (owner 2026-11-24).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_header_pill.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

const _themes = ['mico', 'snapy', 'nuo', 'naqi', 'asri', 'zujaji'];
const _dir = 'lib/src/features/moment/presentation/view/component/';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('moment_bar_hive').path));
  setUp(() {
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
  });
  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
  });

  for (final id in _themes) {
    for (final mode in [Brightness.light, Brightness.dark]) {
      testWidgets('pill under $id (${mode.name}) writes in the theme header ink, on the header gradient', (tester) async {
        Look.apply({themesPalettePoint: id});
        AppThemeMode.setForTest(mode == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light);
        tester.view.physicalSize = const Size(390, 300);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              appBar: AppBarWidget(title: 'Moment', actions: [MomentHeaderPill(label: 'Send', onTap: () {})]),
              body: const SizedBox(),
            ),
          ),
        ));
        await tester.pump();
        final ink = themeColors(mode)!.onHeader;
        expect(find.byKey(const ValueKey('page_header_fill')), findsOneWidget);
        final text = tester.widget<TextWidget>(find.widgetWithText(TextWidget, 'Send'));
        expect(text.style?.color, ink);
        final fill = tester.widget<Material>(find.descendant(of: find.byType(MomentHeaderPill), matching: find.byType(Material)).first);
        expect(fill.color, ink.withValues(alpha: 0.2));
      });
    }
  }

  testWidgets('a dim pill is still tappable, a disabled one is not', (tester) async {
    var taps = 0;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Column(children: [
          MomentHeaderPill(label: 'A', dim: true, onTap: () => taps++),
          MomentHeaderPill(label: 'B', enabled: false, onTap: () => taps += 10),
        ]),
      ),
    ));
    await tester.tap(find.text('A'));
    await tester.tap(find.text('B'));
    expect(taps, 1);
  });

  test('no moments header names a colour of its own', () {
    for (final f in ['report_moment/report_moment_dialog.dart', 'add_moment/add_moment_screen.dart', 'gift_list/gift_rank_screen.dart', 'moment_content/moment_content_screen.dart']) {
      final src = File('$_dir$f').readAsStringSync();
      final from = src.indexOf('AppBarWidget(');
      var depth = 0, to = from;
      for (var i = src.indexOf('(', from); i < src.length; i++) {
        if (src[i] == '(') depth++;
        if (src[i] == ')' && --depth == 0) {
          to = i;
          break;
        }
      }
      final bar = src.substring(from, to);
      expect(bar, isNot(contains('backgroundColor')), reason: f);
      expect(bar, isNot(contains('ColorManager.primary')), reason: f);
      expect(bar, isNot(contains('titleStyle')), reason: f);
      expect(bar, isNot(contains('iconColor')), reason: f);
      expect(bar, isNot(contains('ColorManager.textPrimary')), reason: f);
    }
  });
}
