import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The theme profile menus draw the rows other features register in
/// profileMenuEntries; medals and badges are no longer hard-coded there.
void main() {
  const menus = [
    'lib/src/features/profile/me_looks/grid/grid_menu.dart',
    'lib/src/features/profile/me_looks/chips/chips_menu_list.dart',
  ];
  for (final path in menus) {
    test('$path reads profileMenuEntries, not fixed medals/badges rows', () {
      final src = File(path).readAsStringSync();
      expect(
          src.contains('profileMenuEntries.visible()') ||
              src.contains('profileMenuEntriesAt(') ||
              src.contains('meMenuEntriesAt(') ||
              src.contains('meMenuSpot('),
          isTrue);
      expect(src, isNot(contains('Routes.medalsScreen')));
      expect(src, isNot(contains('Routes.rewardBadgesScreen')));
    });
  }

  test('asri visitor profile no longer wires the dead badges bloc', () {
    for (final p in [
      'lib/src/features/profile/presentation/visitor_profile/screens/visitor_profile_page.dart',
      'lib/src/features/profile/presentation/visitor_profile/widgets/visitor_honor_tab.dart',
    ]) {
      final src = File(p).readAsStringSync();
      expect(src, isNot(contains('GetBadgesBloc')));
      expect(src, isNot(contains('GetMyAllBadges')));
      expect(src, isNot(contains('medals/bloc/badge_bloc')));
    }
  });
}
