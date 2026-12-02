import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/payment_gateways/data/model/shipping_agents_full_data.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:get_it/get_it.dart';

void main() {
  tearDown(() async {
    Places.clear();
    await GetIt.instance.reset();
  });

  test('ChargeAgencyModule fills the charge.shipping_cards place', () {
    expect(Places.entries('charge.shipping_cards'), isEmpty);
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    expect(Places.entry('charge.shipping_cards', 'charge_agency')?.get<Function>('builder'), isNotNull);
  });

  test('fromMap reads the port keys, and a missing key reads as absent', () {
    final m = ShippingAgentsFullDataModel.fromMap({
      'id': 5, 'owner_id': 9, 'name': 'a', 'owner_name': 'o', 'level': 3,
      'payment_methods': [<String, dynamic>{'id': 1, 'name': 'Instapay', 'image': 'a.png'}],
    });
    expect(m.id, 5);
    expect(m.ownerId, 9);
    expect(m.name, 'a');
    expect(m.ownerName, 'o');
    expect(m.level, 3);
    expect(m.paymentMethods, hasLength(1));
    expect(m.paymentMethods.single.name, 'Instapay');
    expect(m.vip, 0);
  });
}
