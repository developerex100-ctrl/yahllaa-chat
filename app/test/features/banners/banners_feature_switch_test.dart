// Banners and splash (app-switch slug `banners_splash`) is installed by one
// module. Closed: no opening screen is offered to the splash and the route does
// not resolve. Open: the opening screen is offered and the route builds. The
// banners.* places draw nothing and load nothing until the
// module fills them.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/banners/banners_module.dart';
import 'package:get_it/get_it.dart';

void main() {
  setUp(() async {
    await GetIt.instance.reset();
    Places.clear();
    AppFeatures.applyFromJson(null);
  });

  test('the places are inert until the feature fills them', () {
    PlaceActions.fire('banners.load', {'place': 'first_list'});
    expect(PlaceActions.available('banners.strip'), isFalse);
    expect(PlaceActions.available('banners.load'), isFalse);
  });

  test('the module fills the strip places only while the switch is open', () {
    appModules.whereType<BannersModule>().single.registerDependencies(GetIt.instance);

    expect(PlaceActions.available('banners.strip'), isTrue);
    expect(PlaceActions.available('banners.load'), isTrue);
    AppFeatures.applyFromJson({
      bannersFeature: {'enabled': false}
    });
    expect(PlaceActions.available('banners.strip'), isFalse);
    expect(PlaceActions.available('banners.load'), isFalse);
  });

  test('the module offers the opening screen only while the switch is open',
      () {
    final module = appModules.whereType<BannersModule>().single;
    module.registerDependencies(GetIt.instance);

    expect(openingScreens.visible().map((s) => s.id), contains('banner'));
    AppFeatures.applyFromJson({
      bannersFeature: {'enabled': false}
    });
    expect(openingScreens.visible().map((s) => s.id), isNot(contains('banner')));
  });

  test('the banner route resolves while open and not when closed', () {
    final module = BannersModule();
    const settings = RouteSettings(name: '/banner_screen');
    expect(module.generateRoute(settings), isNotNull);
    AppFeatures.applyFromJson({
      bannersFeature: {'enabled': false}
    });
    expect(module.generateRoute(settings), isNull);
    expect(module.generateRoute(const RouteSettings(name: '/nope')), isNull);
  });
}
