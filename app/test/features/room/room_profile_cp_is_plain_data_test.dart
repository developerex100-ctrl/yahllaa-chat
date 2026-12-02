import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/data/model/extra_profile_data_model.dart';

/// The room's profile card carries the user's CP partner as plain data
/// (a plain map) and does not import the CP feature.
void main() {
  test('the extra profile data keeps the cp object and reads the partner from it', () {
    final model = ExtraProfileDataModel.fromJson({
      'cp': {
        'id': 5,
        'level': 3,
        'user': {'id': 9, 'name': 'p', 'image': 'p.png'},
        'relation': {'id': 1, 'type': 'cp', 'title': 'Lovers'},
      },
    });
    expect(model.cp!['id'], 5);
    expect(model.cpPartnerName, 'p');
    expect(model.cpPartnerImage, 'p.png');
  });

  test('no cp in the payload means no partner', () {
    expect(ExtraProfileDataModel.fromJson(const {}).cp, isNull);
  });

  test('the two room files no longer import the cp feature', () {
    for (final f in [
      'lib/src/features/room/data/model/extra_profile_data_model.dart',
      'lib/src/features/room/domain/entities/extra_profile_data_entity.dart',
    ]) {
      expect(File(f).readAsStringSync().contains('features/cp/'), isFalse, reason: f);
      expect(File(f).readAsStringSync().contains('cp/cp.dart'), isFalse, reason: f);
    }
  });
}
