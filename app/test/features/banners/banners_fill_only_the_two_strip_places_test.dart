// The banners fill two places, banners.strip and banners.load, and no other: the home / discover / country places of the earlier versions are gone.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/banners/banners_module.dart';
import 'package:get_it/get_it.dart';

void main() {
  setUp(() async {
    await GetIt.instance.reset();
    Places.clear();
    AppFeatures.applyFromJson(null);
  });

  test('the module fills banners.strip and banners.load and none of the old places', () {
    appModules.whereType<BannersModule>().single.registerDependencies(GetIt.instance);

    expect([PlaceActions.available('banners.strip'), PlaceActions.available('banners.load')], [true, true]);
    for (final old in ['home.top_slot', 'home.middle_slot', 'home.discover_slot', 'home.slots_load', 'home.slots_reset', 'home.slots_state', 'live.top_slot']) {
      expect(PlaceActions.available(old), isFalse, reason: old);
    }
  });

  test('no file of the banners feature names an old place', () {
    final hits = <String>[];
    for (final file in Directory('lib/src/features/banners').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      if (RegExp(r'home\.(top|middle|discover)_slot|home\.slots_').hasMatch(file.readAsStringSync())) hits.add(file.path);
    }
    expect(hits, isEmpty);
  });
}
