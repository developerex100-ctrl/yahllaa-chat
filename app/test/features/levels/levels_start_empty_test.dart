import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/ui/app_empty_state.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/data/levels_badges_model.dart';
import 'package:general/src/features/levels/data/user_levels_model.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/view/level_page.dart';
import 'package:general/src/features/levels/view/widgets/level_badge.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

/// Owner 2026-11-05: the levels install empty. The server then answers `levels/badges` with three empty lists; the page must show the kit's
/// empty state (not three tabs of empty tables), and a badge with no picture draws nothing.
class _Badges implements LevelsBadgesUc {
  _Badges(this.json);
  final Map<String, dynamic> json;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  ResultFuture<BaseResponse<BadgesModel>> call() async =>
      Right(BaseResponse(success: true, message: 'ok', data: BadgesModel.fromJson(json)));
}

class _User implements UserLevelsUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  ResultFuture<BaseResponse<UserLevelsModel>> call() async => Right(const BaseResponse(success: true, message: 'ok', data: null));
}


void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('levels_empty').path));
  tearDown(() async => GetIt.instance.reset());

  test('three empty ladders end in the empty state, one level in any ladder is a loaded page', () async {
    final none = LevelBloc(levelsBadgesUc: _Badges({'sender': [], 'receiver': [], 'charge': []}), userLevelUc: _User());
    none.add(const GetLevelsBadges());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(none.state.levelsBadgesRequest, RequestState.empty);
    await none.close();

    final some = LevelBloc(
      levelsBadgesUc: _Badges({'sender': [{'minlevel': 1, 'maxlevel': 3, 'badge': ''}], 'receiver': [], 'charge': []}),
      userLevelUc: _User(),
    );
    some.add(const GetLevelsBadges());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(some.state.levelsBadgesRequest, RequestState.loaded);
    await some.close();
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('the level page of a server with no levels shows the empty state, $mode, no error', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 760);
      addTearDown(t.view.reset);
      final bloc = LevelBloc(levelsBadgesUc: _Badges({'sender': [], 'receiver': [], 'charge': []}), userLevelUc: _User());
      GetIt.instance.registerSingleton<LevelBloc>(bloc);
      await t.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(themeMode: mode, theme: ThemeData.light(), darkTheme: ThemeData.dark(), home: const LevelPage()),
      ));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull);
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.byType(LevelIconsTable), findsNothing);
    });
  }

  testWidgets('a badge with no picture draws nothing', (t) async {
    await t.pumpWidget(const MaterialApp(home: LevelBadge(image: '')));
    expect(find.byType(SizedBox), findsWidgets);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('the level page opened from the menu has a back arrow and its two tabs share the width', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 760);
    addTearDown(t.view.reset);
    GetIt.instance.registerSingleton<LevelBloc>(LevelBloc(levelsBadgesUc: _Badges({'sender': [], 'receiver': [], 'charge': []}), userLevelUc: _User()));
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LevelPage())), child: const Text('go')))),
    ));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byType(TextButton));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byType(LevelPage), findsOneWidget);
    expect(find.byType(BackButtonIcon), findsOneWidget);
    final tabs = find.byType(Tab);
    expect(tabs, findsNWidgets(2));
    expect(t.getSize(tabs.first).width, greaterThan(140), reason: 'each tab takes half of a 360 wide page');
  });
}
