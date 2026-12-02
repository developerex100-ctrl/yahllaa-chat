import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_state.dart';
import 'package:general/src/features/levels/domain/level_badges_entity.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/levels_strings.dart';
import 'package:general/src/features/levels/view/level_page.dart';
import 'package:get_it/get_it.dart';

class _NoBadges implements LevelsBadgesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoUser implements UserLevelsUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}


/// A bloc that keeps the state it is given and ignores the events the page sends (no network).
class _FakeLevelBloc extends LevelBloc {
  _FakeLevelBloc()
      : super(levelsBadgesUc: _NoBadges(), userLevelUc: _NoUser());

  void show(AllLevelsState s) => emit(s);

  @override
  void add(LevelsEvent event) {}
}

Widget _app(TextDirection dir, ThemeMode mode, [Widget home = const LevelPage()]) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        themeMode: mode,
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        builder: (c, w) => Directionality(textDirection: dir, child: w!),
        home: home,
      ),
    );

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync("levels_render").path));
  tearDown(() async => GetIt.instance.reset());

  for (final dir in TextDirection.values) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final full in [false, true]) {
        testWidgets('level page ${full ? 'full' : 'empty'} $dir $mode: draws, tabs switch, no overflow', (t) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = const Size(360, 760);
          addTearDown(t.view.reset);
          final bloc = _FakeLevelBloc();
          GetIt.instance.registerSingleton<LevelBloc>(bloc);
          bloc.show(full
              ? const AllLevelsState(
                  levelsBadgesRequest: RequestState.loaded,
                  levelsBadges: BadgesEntity(
                    sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
                    reciver: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
                  ),
                )
              : const AllLevelsState(levelsBadgesRequest: RequestState.empty));
          await t.pumpWidget(_app(dir, mode));
          await t.pump(const Duration(milliseconds: 300));
          expect(t.takeException(), isNull);
          expect(find.byType(LevelTabBar), findsOneWidget);
          // a pushed page: the tabs share the width, they are not the scrolling header row of a main tab
          final bar = t.widget<TabBar>(find.descendant(of: find.byType(LevelTabBar), matching: find.byType(TabBar)));
          expect(bar.isScrollable, isFalse);
          if (full) {
            expect(find.byType(LevelLadderView), findsOneWidget);
            expect(find.text(LevelsStrings.wealthDescription), findsOneWidget);
            await t.tap(find.text(LevelsStrings.charm), warnIfMissed: true);
            await t.pump();
            await t.pump(const Duration(seconds: 1));
            expect(find.text(LevelsStrings.charmDescription), findsOneWidget);
            expect(t.takeException(), isNull);
          }
        });
      }
    }
  }
}
