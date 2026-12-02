import 'package:general/src/features/mall/mall_routes.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/routes/routes.dart';
import 'package:general/src/features/mall/mall_module.dart';
import 'package:get_it/get_it.dart';

/// The store row under the wallet comes from the mall module: no module, no row.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('mall_module_hive').path));
  tearDown(() async {
    profileMenuEntries.clear();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  test('no module: the classic card has no store row', () {
    expect(
      profileMenuEntriesAt(
          ProfileMenuSkin('classic'), ProfileMenuSpot.after('wallet')),
      isEmpty,
    );
  });

  test('the store row declares its panel icon key, so the admin can swap the picture', () {
    expect(mallMenuEntry.iconKey, 'mall.menu.icon');
  });

  test('registering MallModule adds the store row at afterWallet, order 1', () {
    // registerDependencies wires the whole feature; the row is its slot entry.
    expect(profileMenuEntries.visible(), isEmpty);
    profileMenuEntries.register(mallMenuEntry);
    final rows = profileMenuEntriesAt(
        ProfileMenuSkin('classic'), ProfileMenuSpot.after('wallet'));
    expect(rows.single.id, mallMenuEntryId);
    expect(rows.single.order, 1);
    expect(rows.single.feature, 'mall');
    expect(rows.single.hasDot, isTrue);
    expect(rows.single.iconBuilders.keys,
        {ProfileMenuSkin('header_art'), ProfileMenuSkin('grid')});
    expect(rows.single.spotIn(ProfileMenuSkin('grid')), ProfileMenuSpot.standard);
    expect(rows.single.titleIn(ProfileMenuSkin('classic')), 'Store');
  });

  test('the module itself registers the row in registerDependencies', () {
    final di = GetIt.instance;
    // Dependencies are lazy, so nothing is built; only the slot entry lands.
    MallModule().registerDependencies(di);
    expect(profileMenuEntries.visible().map((e) => e.id), [mallMenuEntryId, bagMenuEntryId]);
    expect(
      MallModule().generateRoute(const RouteSettings(name: MallRoutes.screen)),
      isNotNull,
    );
  });
}
