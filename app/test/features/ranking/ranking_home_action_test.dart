import 'dart:io';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:get_it/get_it.dart';

/// The modules that fill the home header row (split out of home_actions_row_test).
void main() {
  // The composed app registers every module, and one of them listens on a platform channel: that needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  tearDown(() {
    homeActions.clear();
    AppFeatures.reset();
  });

  test('the ranking module (not games) puts the trophy in the slot, once, even '
      'when it registers again after a container rebuild', () {
    RankingModule().registerDependencies(GetIt.asNewInstance());
    RankingModule().registerDependencies(GetIt.asNewInstance());
    expect(homeActions.all.map((a) => a.id), ['ranking', 'ranking_cards', 'ranking_stars']);
  });

  test('ranking installed alone still has its trophy', () {
    RankingModule().registerDependencies(GetIt.asNewInstance());
    expect(homeActions.visible().map((a) => a.id), ['ranking_cards', 'ranking_stars', 'ranking']);
  });

  test('the app as composed (every module in appModules) has the ranking '
      'trophy', () {
    final container = GetIt.asNewInstance();
    for (final module in appModules) {
      module.registerDependencies(container);
    }
    expect(homeActions.all.map((a) => a.id), contains('ranking'),
        reason: 'RankingModule must stay listed in lib/src/app_modules.dart');
  });
}
