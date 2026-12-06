import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/data/model/search_user_agency_model.dart';

/// The agency wallet hands payment's card a plain map (core ShippingAgentCards port), not a payment model.
void main() {
  test('toShippingAgentMap carries the keys the card port documents', () {
    final agency = Agency.fromJson({
      'id': 7,
      'name': 'Agent',
      'image': 'a.png',
      'owner': {'id': 3, 'name': 'Owner', 'payment_getaway': [{'x': 1}], 'countries': [{'y': 2}]},
    });

    final map = agency.toShippingAgentMap();

    expect(map.keys.toSet(), {
      'id', 'name', 'image', 'owner_id', 'owner_image', 'owner_name', 'phone', 'uid',
      'payment_getaway', 'countries', 'frame', 'frame_id', 'level', 'vip', 'charge_count',
    });
    expect([map['id'], map['name'], map['image'], map['owner_id'], map['owner_name']], [7, 'Agent', 'a.png', 3, 'Owner']);
  });
}
