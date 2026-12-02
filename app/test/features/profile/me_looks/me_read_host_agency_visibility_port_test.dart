import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The agency doors in the theme profile menus belong to the agency feature's own menu rows (the rows carry their own visibility), so the
/// theme screens neither read the ConstantsManager flag the agency feature no longer owns nor name the agency port themselves.
void main() {
  const screens = [
    'lib/src/features/profile/me_looks/grid/grid_menu.dart',
    'lib/src/features/profile/me_looks/chips/chips_menu_list.dart',
  ];

  for (final path in screens) {
    test('$path draws the registered rows and reads no agency flag', () {
      final src = File(path).readAsStringSync();
      expect(src, isNot(contains('ConstantsManager.isHostAgencyVisible')));
      expect(src, isNot(contains('agency_kit')));
      expect(src, isNot(contains('HostAgencyVisibility')));
      expect(src, contains('meMenu'));
    });
  }
}
