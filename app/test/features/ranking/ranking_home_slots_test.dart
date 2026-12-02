import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:get_it/get_it.dart';

/// The home page does not know the top-users data: the stars strip, the first
/// load and the pull-to-refresh all arrive through slots the ranking module fills.
void main() {
  tearDown(() {
    homeActions.clear();
    homeShownHooks.clear();
    homeRefreshHooks.clear();
    AppFeatures.reset();
  });

  test('the module fills the body strip, the shown hook and the refresh hook', () {
    RankingModule().registerDependencies(GetIt.asNewInstance());
    expect(
      homeActions.visible().where((a) => a.placement == HomeActionPlacement.body).map((a) => a.id),
      ['ranking_stars'],
    );
    expect(homeShownHooks.visible().map((h) => h.id), ['ranking_top_users']);
    expect(homeRefreshHooks.visible().map((h) => h.id), ['ranking_top_users']);
  });

  test('closed by the server => none of the three is visible', () {
    RankingModule().registerDependencies(GetIt.asNewInstance());
    AppFeatures.applyFromJson({'ranking': {'enabled': false}});
    expect(homeActions.visible().where((a) => a.placement == HomeActionPlacement.body), isEmpty);
    expect(homeShownHooks.visible(), isEmpty);
    expect(homeRefreshHooks.visible(), isEmpty);
  });

  test('the user search feature holds no top-users bloc, use case or model', () {
    final hits = <String>[];
    for (final e in Directory('lib/src/features/user_search').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final s = e.readAsStringSync();
      if (s.contains('FetchTopUserImage') || s.contains('TopRankImages') || s.contains('SRRCarousel')) {
        hits.add(e.path);
      }
    }
    expect(hits, isEmpty);
  });
}
