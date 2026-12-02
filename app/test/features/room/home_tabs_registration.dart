import 'package:general/src/core/base/app_features.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/slots.dart' show homeTabs;
import 'package:general/src/components/discover/discover_module.dart';
import 'package:general/src/features/live/live_module.dart' show liveHomeTab;
import 'package:general/src/features/room/presentation/home_rooms/rooms_home_tabs.dart' show roomsHomeTab;

/// The server's `features` table for the three home-tab features: every one installed and
/// open, except [closed] (`enabled:false`) and [missing] (no row, as on a server that never
/// installed it).
void homeFeatureRows({Set<String> closed = const {}, Set<String> missing = const {}}) {
  AppFeatures.applyFromJson({
    for (final slug in const ['voice_rooms', 'live', 'discover'])
      if (!missing.contains(slug)) slug: {'enabled': !closed.contains(slug)},
  });
}

/// The home strip as the full app registers it (rooms and live from their own modules,
/// discover from the home) on a server that has all three installed and open.
void registerAllHomeTabs() {
  homeTabs.clear();
  homeTabs.register(roomsHomeTab);
  homeTabs.register(liveHomeTab);
  DiscoverModule().registerDependencies(GetIt.instance);
  homeFeatureRows();
}
