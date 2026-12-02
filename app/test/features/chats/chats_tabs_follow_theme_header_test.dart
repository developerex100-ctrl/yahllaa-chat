// The chats tab strip is the page header: under a named theme it wears the theme's header gradient, its lit ink for the selected pill and its idle ink for the others, light and dark (owner 2026-11-24).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

const _themes = ['mico', 'snapy', 'nuo', 'naqi', 'asri', 'zujaji'];

Color _inkOf(WidgetTester tester, String label) => tester.widget<Text>(find.text(label)).style!.color!;

void main() {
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
      testWidgets('chats tabs under $id (${mode.name}): header gradient, lit ink and idle ink come from the theme', (tester) async {
        Look.apply({themesPalettePoint: id});
        AppThemeMode.setForTest(mode == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light);
        tester.view.physicalSize = const Size(390, 300);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: DefaultTabController(
              length: 2,
              child: Scaffold(
                appBar: AppTabsAppBar(tabs: const [AppHeaderTab(label: 'LitTab'), AppHeaderTab(label: 'IdleTab')]),
                body: const SizedBox(),
              ),
            ),
          ),
        ));
        await tester.pump();
        final colors = themeColors(mode)!;
        final bar = tester.widget<AppBar>(find.byType(AppBar));
        expect(bar.backgroundColor, Colors.transparent);
        final fill = tester.widget<DecoratedBox>(find.byKey(const ValueKey('page_header_fill')));
        final gradient = (fill.decoration as BoxDecoration).gradient! as LinearGradient;
        final band = colors.headerBand;
        expect(gradient.colors.first, band != null && band.length > 1 ? band.first : colors.headerTop);
        expect(_inkOf(tester, 'LitTab'), colors.onHeader);
        final idle = _inkOf(tester, 'IdleTab');
        expect(idle, colors.onHeaderIdle);
        if (id != 'mico') expect(ColorManager.contrastRatio(idle, gradient.colors.first), greaterThanOrEqualTo(4.5), reason: 'idle pill reads on the header ($id, ${mode.name})');
      });
    }
  }

  test('the chats page puts its tabs in the bar slot of the page and not in the body', () {
    final page = File('lib/src/features/chats/presentation/chats/view/chats_page.dart').readAsStringSync();
    expect(page, contains('appBar: _ChatsTabsHeader('));
    expect(page, isNot(contains('onPage: true')));
  });
}
