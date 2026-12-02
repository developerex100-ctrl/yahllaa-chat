// Games without ranking has no trophy. Apart from ranking_home_action_test.dart so that base + ranking alone keeps that one.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/games/games_module.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

void main() {
  // The games module opens a box when it registers.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  tearDown(() {
    homeActions.clear();
    AppFeatures.reset();
  });

  test('games without ranking has no trophy', () {
    GamesModule().registerDependencies(GetIt.asNewInstance());
    expect(homeActions.visible().map((a) => a.id), ['games']);
  });
}
