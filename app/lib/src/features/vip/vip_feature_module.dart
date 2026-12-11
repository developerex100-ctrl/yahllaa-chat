import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'package:general/src/core/base/feature_module.dart';
import 'presentation/vip_page.dart';

/// Plugs the VIP feature into the app: its page is reached from the profile menu row, and the route
/// keeps a deep link working.
class VipFeatureModule implements FeatureModule {
  @override
  void registerDependencies(GetIt di) {}

  @override
  Route<dynamic>? generateRoute(RouteSettings settings) {
    if (settings.name == '/vip') {
      return MaterialPageRoute<void>(builder: (_) => const VipPageScreen());
    }

    return null;
  }
}
