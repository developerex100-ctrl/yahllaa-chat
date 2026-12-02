// Owner decision 2026-11-24: every inner page's header wears the theme like the home and the profile, no colour of the feature's own.
// The levels page: the title bar and the tabs under it (inside the header) take the theme's header and ink, light and dark.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/ui/theme_header.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_state.dart';
import 'package:general/src/features/levels/domain/level_badges_entity.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/view/level_page.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

class _NoBadges implements LevelsBadgesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoUser implements UserLevelsUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeLevelBloc extends LevelBloc {
  _FakeLevelBloc() : super(levelsBadgesUc: _NoBadges(), userLevelUc: _NoUser()) {
    emit(const AllLevelsState(
      levelsBadgesRequest: RequestState.loaded,
      levelsBadges: BadgesEntity(sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')], reciver: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')]),
    ));
  }

  @override
  void add(LevelsEvent event) {}
}

const _themes = ['mico', 'snapy', 'nuo', 'naqi', 'asri', 'zujaji'];

Future<void> _open(WidgetTester t, Brightness mode) async {
  AppThemeMode.setForTest(mode == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(360, 760);
  addTearDown(t.view.reset);
  GetIt.instance.registerSingleton<LevelBloc>(_FakeLevelBloc());
  await t.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => const MaterialApp(home: LevelPage())));
  await t.pump(const Duration(milliseconds: 300));
}

TabBar _tabs(WidgetTester t) => t.widget<TabBar>(find.descendant(of: find.byType(LevelTabBar), matching: find.byType(TabBar)));

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('levels_header').path));
  setUp(() {
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
  });
  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    await GetIt.instance.reset();
  });

  for (final mode in [Brightness.light, Brightness.dark]) {
    testWidgets('no theme (${mode.name}): the tabs sit in the panel header and wear its ink', (t) async {
      await _open(t, mode);
      expect(find.descendant(of: find.byType(AppBar), matching: find.byType(LevelTabBar)), findsOneWidget, reason: 'the tabs are inside the header');
      expect(t.widget<AppBar>(find.byType(AppBar)).backgroundColor, AppRole.bar);
      expect(_tabs(t).labelColor, AppRole.onBar);
      expect(_tabs(t).indicatorColor, AppRole.onBar);
    });

    for (final id in _themes) {
      testWidgets('$id (${mode.name}): header and tabs take the theme header and its ink', (t) async {
        Look.apply({themesPalettePoint: id});
        await _open(t, mode);
        final ink = themeColors(mode)!.onHeader;
        expect(find.byType(ThemeHeader), findsOneWidget, reason: "the theme header is painted once behind the page");
        expect(find.byKey(const ValueKey("page_header_fill")), findsNothing, reason: "the bar paints no second header over it");
        expect(find.descendant(of: find.byType(AppBar), matching: find.byType(LevelTabBar)), findsOneWidget);
        expect(t.widget<AppBar>(find.byType(AppBar)).foregroundColor, ink);
        expect(_tabs(t).labelColor, ink);
        expect(_tabs(t).indicatorColor, ink);
        expect(_tabs(t).unselectedLabelColor, themeColors(mode)!.onHeaderIdle, reason: "the idle tab is the theme idle ink the home uses");
        final colors = themeColors(mode)!;
        final bands = [colors.headerTop, colors.headerTop, colors.headerEnd]; // held on headerTop down to solidUntil, then it runs to headerEnd
        if (ThemeHeader.sourceNow(mode).isGradient) {
          final g = (t.widget<Container>(find.byKey(const ValueKey('theme_header_gradient'))).decoration! as BoxDecoration).gradient! as LinearGradient;
          expect(g.colors, bands, reason: 'the header is drawn in the theme colours');
        }
        // the colour the tab really sits on: the header's gradient at the tab's middle (y / h), with the page colour laid over it by the fade there
        final header = t.widget<ThemeHeader>(find.byType(ThemeHeader));
        final h = header.height ?? t.view.physicalSize.width * ThemeHeader.heightOfWidth;
        final y = t.getCenter(find.byType(LevelTabBar)).dy;
        final share = (y / h).clamp(0.0, 1.0);
        final from = (header.solidUntil / h).clamp(0.0, 0.9);
        final stops = [0.0, for (final s in ThemeHeader.fadeStops) from + s * (1 - from)];
        final cover = [0.0, ...ThemeHeader.fadeCover];
        var alpha = 1.0;
        for (var i = 0; i < stops.length - 1; i++) {
          if (share <= stops[i + 1]) {
            alpha = cover[i] + (cover[i + 1] - cover[i]) * ((share - stops[i]) / (stops[i + 1] - stops[i]));
            break;
          }
        }
        final wash = share <= from ? colors.headerTop : Color.lerp(colors.headerTop, colors.headerEnd, (share - from) / (1 - from))!;
        final behind = Color.alphaBlend((header.fadeTo ?? ColorManager.scaffoldBg).withValues(alpha: alpha), wash);
        final idle = Color.alphaBlend(_tabs(t).unselectedLabelColor!, behind);
        // mico: white on its brand purple headerTop, 2.93 measured; owner wants the Mico look exactly. The other five themes keep 4.5.
        final floor = id == 'mico' ? 2.9 : 4.5;
        expect(ColorManager.contrastRatio(ink, behind), greaterThanOrEqualTo(floor), reason: '$id ${mode.name}: the lit tab reads at y=$y of $h (on $behind)');
        expect(ColorManager.contrastRatio(idle, behind), greaterThanOrEqualTo(floor), reason: '$id ${mode.name}: the idle tab reads at y=$y of $h (on $behind)');
      });
    }
  }
}
