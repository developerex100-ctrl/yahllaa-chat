import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/payment_gateways/charge_agency_config.dart';
import 'package:general/src/features/payment_gateways/charge_agency_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:flutter/widgets.dart';
import 'package:general/src/features/auth/data/model/config_model.dart';
import 'package:general/src/features/auth/presentation/splash/config_app/config_app_bloc.dart';
import 'package:get_it/get_it.dart';

/// "Shipping from the agency" reaches the wallet screen only through the payment module registering it:
/// no module, no row.
void main() {
  tearDown(() async {
    Places.clearPlace('wallet.topup');
    await GetIt.instance.reset();
  });

  test('registering ChargeAgencyModule puts the charge-agency row in the wallet top-up methods', () {
    expect(Places.entries('wallet.topup'), isEmpty);
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    final e = Places.entries('wallet.topup').single;
    expect(e.id, 'charge_agency');
    expect(e.get<String>('titleKey'), ChargeAgencyStrings.shippingFromTheAgency);
    expect(e.feature, isNull);
    expect(e.get<bool Function(BuildContext)>('visible'), isNotNull, reason: 'the panel switch is_show_shipping_agencies must still gate the row');
  });

  testWidgets('the row follows the panel switch (a server that never sends it means closed)', (tester) async {
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    final e = Places.entries('wallet.topup').single;
    late BuildContext ctx;
    await tester.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));

    for (final c in {true: true, false: false}.entries) {
      chargeAgenciesShown.value = c.key;
      expect(e.get<bool Function(BuildContext)>('visible')!(ctx), c.value, reason: 'is_show_shipping_agencies=${c.key}');
    }
    expect(chargeAgenciesShown.defaultValue, isFalse);
    chargeAgenciesShown.value = chargeAgenciesShown.defaultValue;
    expect(e.get<bool Function(BuildContext)>('visible')!(ctx), isFalse, reason: 'an answer without the key means closed');
  });

  test('the real appModules list includes PaymentModule exactly once', () {
    expect(appModules.whereType<ChargeAgencyModule>(), hasLength(1));
  });
}
