import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/features/levels/levels_reading.dart';

/// The levels feature fills `profile.tiers` with plain values read from the user's extras.
void main() {
  tearDown(Places.clear);

  Map<String, Object?>? read(UserExtras extras) {
    registerLevelsReading();
    final fn = Places.entries('profile.tiers').single.get<Map<String, Object?>? Function(UserExtras)>('read')!;
    return fn(extras);
  }

  test('the plates come from the level object, as plain strings', () {
    final out = read(const UserExtras({
      'level': {'sender_img': 'https://x/s.png', 'receiver_img': 'https://x/r.png'},
    }));
    expect(out, {'senderPlate': 'https://x/s.png', 'receiverPlate': 'https://x/r.png'});
  });

  test('no level object: nothing is returned, so nothing is drawn', () {
    expect(read(const UserExtras({})), isNull);
  });
}
