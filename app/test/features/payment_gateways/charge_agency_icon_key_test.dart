import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/payment_gateways/charge_agency_assets.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';

/// The charging agency row of the profile menu is an icon the panel may swap: the entry names its key (the one the server's feature.json declares)
/// and the picture bundled under it stays the default the panel's upload replaces.
void main() {
  test('the charging agency menu row declares the panel icon key the server declares', () {
    expect(chargeAgencyMenuEntry.iconKey, 'payment_gateways.menu.charge_agency');
  });

  test('the bundled default of that icon is a file of the app', () {
    expect(File(ChargeAgencyAssets.chargeAgencyIcon).existsSync(), isTrue);
  });
}
