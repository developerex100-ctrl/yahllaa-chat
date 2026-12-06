import 'dart:io';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/charge_rates.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/domain/entity/charge_rates_entity.dart';
import 'package:get_it/get_it.dart';

/// Payment reads the send rates through core's ChargeRates port; the agency feature is the one that provides it.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  test('AgencyModule provides the ChargeRates source', () {
    ChargeRates.clear();
    expect(ChargeRates.available, isFalse);

    AgencyModule().registerDependencies(GetIt.asNewInstance());

    expect(ChargeRates.available, isTrue);
    ChargeRates.clear();
  });

  test('the entity answers the snapshot questions per target; an unknown target reads as user', () {
    const ChargeRatesSnapshot s = ChargeRatesEntity(
      rates: ChargeRateAmounts(self: 1, user: 2, agency: 3),
      minimums: ChargeRateAmounts(self: 10, user: 20, agency: 30),
      enabled: ChargeEnabledFlags(self: false, user: true, agency: false),
    );

    expect([s.rateFor('self'), s.rateFor('agency'), s.rateFor('other')], [1, 3, 2]);
    expect([s.minimumFor('self'), s.minimumFor('agency'), s.minimumFor('x')], [10, 30, 20]);
    expect([s.enabledFor('self'), s.enabledFor('agency'), s.enabledFor('x')], [false, false, true]);
  });
}
