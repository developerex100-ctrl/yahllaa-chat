// The header of the room and music pages is the base's one (AppTopBar / AppBarWidget): no colour of the feature's own, so it follows the theme
// light and dark. The home tab screen is pumped for real; the other pages need blocs and the network, so their bar is read from the source:
// a colour, a title ink or an icon ink written on the bar of a page is what this test refuses.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/home/view/home_page.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

const _pink = Color(0xFFFF00AA);

Future<void> _pump(WidgetTester tester, Brightness mode) async {
  AppThemeMode.setForTest(mode == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light);
  tester.view.physicalSize = const Size(390, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(
      home: HomeTabScreen(
        tabId: 'none',
        buildBody: (_) => const SizedBox(),
        backgroundColor: _pink,
        foregroundColor: _pink,
        wrap: (c) => c,
      ),
    ),
  ));
  await tester.pump();
}

/// The text of one `appBar:` block of a page, from `AppBarWidget(` to the first line that closes it at the same indent.
String _bar(String path, String opener) {
  final lines = File(path).readAsLinesSync();
  final start = lines.indexWhere((l) => l.contains(opener));
  expect(start, greaterThanOrEqualTo(0), reason: '$opener in $path');
  final indent = lines[start].length - lines[start].trimLeft().length;
  final out = <String>[];
  for (var i = start; i < lines.length; i++) {
    out.add(lines[i]);
    final l = lines[i];
    if (i > start && l.length - l.trimLeft().length == indent && l.trimLeft().startsWith(')')) break;
  }
  return out.join('\n');
}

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

  for (final mode in [Brightness.light, Brightness.dark]) {
    for (final theme in [null, 'mico', 'asri']) {
      testWidgets('home tab screen: the header is the base one, never the skin colour (${mode.name}, ${theme ?? 'no theme'})', (tester) async {
        if (theme != null) Look.apply({themesPalettePoint: theme});
        await _pump(tester, mode);
        final bar = tester.widget<AppBar>(find.byType(AppBar));
        final paint = PageHeaderPaint.of(ColorManager.palette.isDark ? Brightness.dark : Brightness.light);
        expect(bar.backgroundColor, isNot(_pink));
        expect(bar.foregroundColor, isNot(_pink));
        if (BackgroundImgWidget.hasChosenHeaderBand) {
          expect(bar.backgroundColor, ColorManager.transparent, reason: 'a chosen band is painted behind the bar: the bar is clear over it');
        } else if (paint == null) {
          expect(bar.backgroundColor, AppRole.bar);
          expect(find.byKey(const ValueKey('page_header_fill')), findsNothing);
        } else {
          expect(find.byKey(const ValueKey('page_header_fill')), findsOneWidget, reason: 'the theme gradient is the header');
          expect(bar.foregroundColor, paint.ink);
        }
      });
    }
  }

  group('the bars of the pages carry no colour of their own', () {
    const room = 'lib/src/features/room/presentation/';
    const music = 'lib/src/features/music/presentation/view/';
    final bars = <String, String>{
      '${room}setting/view/setting_page.dart': 'AppBarWidget(',
      '${room}admins_in_room/view/admins_room_page.dart': 'AppBarWidget(',
      '${room}setting/view/component/edit_name_intro_screen.dart': 'AppBarWidget(',
      '${music}music_page.dart': 'AppBarWidget(',
      '${music}music_server_page.dart': 'AppBarWidget(',
      '${music}component/music_list.dart': 'AppBarWidget(',
    };
    bars.forEach((path, opener) {
      test(path.split('/').last, () {
        final bar = _bar(path, opener).split('actions:').first;
        for (final own in ['backgroundColor', 'titleStyle', 'iconColor', 'ColorManager.black', 'ColorManager.white']) {
          expect(bar.contains(own), isFalse, reason: '$own on the bar of $path');
        }
      });
    });

    test('the music pages do not paint the page white', () {
      for (final f in ['music_page.dart', 'music_server_page.dart', 'component/music_list.dart']) {
        expect(File('$music$f').readAsStringSync().contains('backgroundColor: ColorManager.white'), isFalse, reason: f);
      }
    });

    test('the room tab strip takes its ink from the page header, not from the panel header role', () {
      final src = File('${room}home/view/components/tab_bar_body.dart').readAsStringSync();
      expect(src.contains('ColorManager.headerColor'), isFalse);
      expect(src.contains('PageHeaderPaint.of'), isTrue);
    });

    test('the countries strip of the rooms list is not a transparent app bar', () {
      expect(File('${room}home_rooms/view/all_view_body.dart').readAsStringSync().contains('SliverAppBar'), isFalse);
    });
  });
}
