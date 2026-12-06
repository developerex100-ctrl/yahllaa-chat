import 'package:general/src/core/model/my_data_model.dart';
// The agency doors in the profile menu belong to the agency and charge-agency
// features: they register ProfileMenuEntry rows, and the four profile skins no
// longer draw them by hand. A build without those features shows neither row.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/components/agency_kit/host_agency_visibility.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/string_manager.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';

void main() {
  late BuildContext context;

  void resetWorld() {
    profileMenuEntries.clear();
    profileMenuEntries.register(agencyMenuEntry);
    profileMenuEntries.register(chargeAgencyMenuEntry);
    HostAgencyVisibility.clear();
    const MyDataModel().clearInstance();
    AppFeatures.reset();
  }

  setUp(resetWorld);

  tearDown(() {
    profileMenuEntries.clear();
    HostAgencyVisibility.clear();
    AppFeatures.reset();
  });

  Future<void> pumpContext(WidgetTester tester) async {
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));
  }

  List<String> shown() => [
        for (final e in profileMenuEntries.visible())
          if (e.visible?.call(context) != false) e.id,
      ];

  testWidgets('the agency row follows the panel switch', (tester) async {
    await pumpContext(tester);
    expect(shown(), isNot(contains('agency')));
    HostAgencyVisibility.set(true);
    expect(shown(), contains('agency'));
  });

  testWidgets('the charge-agency row shows for user types 3 and 6 only',
      (tester) async {
    await pumpContext(tester);
    expect(shown(), isNot(contains('charge_agency')));
    MyDataModel.updateExtras({'user_types': [3]});
    expect(shown(), contains('charge_agency'));
    MyDataModel.updateExtras({'user_types': <int>[]});
    MyDataModel.updateExtras({'user_types': [6]});
    expect(shown(), contains('charge_agency'));
  });

  testWidgets('closing the feature from the panel hides its row',
      (tester) async {
    await pumpContext(tester);
    HostAgencyVisibility.set(true);
    MyDataModel.updateExtras({'user_types': [3]});
    AppFeatures.applyFromJson({
      'agencies': {'enabled': false},
      'payment_gateways': {'enabled': false},
    });
    expect(shown(), isEmpty);
  });

  test('no profile skin draws the agency rows by hand any more', () {
    for (final path in const [
      'lib/src/features/layout/presentation/menu/third_card_body.dart',
      'lib/src/features/profile/presentation/profile/view/profile_screen.dart',
      'lib/src/features/profile/me_looks/grid/grid_menu.dart',
      'lib/src/features/profile/me_looks/chips/chips_menu_list.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src, isNot(contains('newAgencyScreen')), reason: path);
      expect(src, isNot(contains('chargeAgencyScreen')), reason: path);
    }
  });
}
