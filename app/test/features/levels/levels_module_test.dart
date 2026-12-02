import 'package:general/src/features/levels/levels_routes.dart';
import 'package:general/src/features/levels/levels_strings.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/bloc/my_level/get_my_level_bloc.dart';
import 'package:general/src/features/levels/bloc/my_level/get_my_level_event.dart';
import 'package:general/src/features/levels/levels_module.dart';
import 'package:get_it/get_it.dart';

/// The levels row, the two level routes and the gift sheet's level bar all come
/// from the levels module: no module, no row, no route, no bar.
void main() {
  tearDown(() async {
    profileMenuEntries.clear();
    Places.clear();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  test('registering LevelsModule puts the levels row first among the rows', () {
    expect(profileMenuEntries.visible(), isEmpty);
    LevelsModule().registerDependencies(GetIt.instance);
    final e = profileMenuEntries.visible().single;
    expect(e.id, levelsMenuEntryId);
    expect(e.placement, ProfileMenuPlacement.menu);
    expect(e.feature, 'levels');
    expect(e.iconKey, 'levels.menu.icon', reason: 'the key the panel lists the levels icon under (server feature.json slots.app_icons)');
    expect(e.order, lessThan(10));
    expect(e.titleIn(ProfileMenuSkin('classic')), 'Level');
    expect(e.titleIn(ProfileMenuSkin('grid')), 'Grade');
  });

  test('the module owns the level route and nothing else', () {
    final m = LevelsModule();
    expect(
      m.generateRoute(const RouteSettings(name: LevelsRoutes.level)),
      isNotNull,
    );
    expect(
      m.generateRoute(const RouteSettings(name: '/tiers_view')),
      isNull,
      reason: 'the room level page is not the levels feature any more',
    );
    expect(
      m.generateRoute(const RouteSettings(name: '/other_feature_route')),
      isNull,
    );
  });

  test('without the module nothing refreshes and nothing is drawn', () async {
    expect(await Places.call('levels.refresh', {'what': 'mine'}), isNull);
    expect(Places.entries('levels.bar'), isEmpty);
  });

  test('the module fills levels.bar with the level progress section', () {
    LevelsModule().registerDependencies(GetIt.instance);
    final builder = Places.entry('levels.bar', 'levels')!
        .get<Widget Function(BuildContext, Map<String, Object?>)>('builder')!;
    final w = builder(_Ctx(), const {
      'levelTextColor': Colors.white,
      'progressBarColor': Colors.white,
      'progressBackgroundColor': Colors.white,
      'descriptionTextColor': Colors.white,
      'progressBarHeight': 2.0,
      'showDivider': false,
      'dividerColor': Colors.white,
    });
    expect(w.runtimeType.toString(), 'LevelProgressSection');
  });
  test(
    'the classic card draws "Level" first among its rows, with no other feature',
    () {
      LevelsModule().registerDependencies(GetIt.instance);
      final rows = profileMenuEntriesAt(
        ProfileMenuSkin('classic'),
        ProfileMenuSpot.standard,
      );
      expect(rows.first.id, levelsMenuEntryId);
      expect(
        rows.first.titleIn(ProfileMenuSkin('classic')),
        LevelsStrings.myLevel,
      );
      expect(
        rows.first.iconIn(ProfileMenuSkin('classic')),
        isNot(same(rows.first.iconBuilder)),
      );
    },
  );

  test('the empty base draws no level row in any skin', () {
    for (final skin in const [ProfileMenuSkin('header_art'), ProfileMenuSkin('classic'), ProfileMenuSkin('grid'), ProfileMenuSkin('chips')]) {
      for (final spot in [
        ProfileMenuSpot.standard,
        ProfileMenuSpot.first,
        ProfileMenuSpot.hidden,
        const ProfileMenuSpot.before('level'),
        const ProfileMenuSpot.after('charge_agency'),
        const ProfileMenuSpot.after('wallet'),
      ]) {
        expect(profileMenuEntriesAt(skin, spot), isEmpty);
      }
    }
    for (final f in [
      'lib/src/features/layout/presentation/menu/third_card_body.dart',
      'lib/src/features/profile/presentation/profile/view/profile_screen.dart',
      'lib/src/features/profile/me_looks/grid/grid_menu.dart',
    ]) {
      // A base that has no such screen has nothing to draw a row on.
      if (!File(f).existsSync()) continue;
      expect(
        File(f).readAsStringSync().contains('LevelsRoutes.level'),
        isFalse,
        reason: '$f draws a level row of its own',
      );
    }
  });

  test(
    'levels.refresh sends the right event to the right bloc',
    () async {
      LevelsModule().registerDependencies(GetIt.instance);
      GetIt.instance.unregister<GetMyLevelBloc>();
      GetIt.instance.unregister<LevelBloc>();
      final mine = _Mine();
      final page = _Page();
      GetIt.instance.registerSingleton<GetMyLevelBloc>(mine);
      GetIt.instance.registerSingleton<LevelBloc>(page);

      await Places.call('levels.refresh', {'what': 'mine'});
      expect(mine.events.single, isA<GetMyLevelData>());
      expect(page.events, isEmpty);

      await Places.call('levels.refresh', {'what': 'page'});
      expect(page.events.single, isA<GetUserLevels>());
      expect(mine.events, hasLength(1));
    },
  );

  for (final place in ['levels.bar', 'levels.refresh']) {
    test('when the server closes the levels feature, $place goes away with it', () async {
      LevelsModule().registerDependencies(GetIt.instance);
      expect(Places.entries(place), isNotEmpty);

      AppFeatures.applyFromJson({'levels': {'enabled': false}});

      expect(Places.entries(place), isEmpty);
      expect(await Places.call(place, {'what': 'mine'}), isNull);
      expect(profileMenuEntries.visible(), isEmpty);
    });
  }
  test('the levels feature registers no place for a room: it does not know rooms', () {
    LevelsModule().registerDependencies(GetIt.instance);
    expect(Places.entries('levels.room_page'), isEmpty);
  });


  test('the real appModules list carries LevelsModule exactly once', () {
    expect(appModules.whereType<LevelsModule>(), hasLength(1));
  });
}

class _Mine implements GetMyLevelBloc {
  final events = <Object>[];
  @override
  void add(GetMyLevelEvent event) => events.add(event);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Page implements LevelBloc {
  final events = <Object>[];
  @override
  void add(LevelsEvent event) => events.add(event);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Ctx extends Fake implements BuildContext {}
