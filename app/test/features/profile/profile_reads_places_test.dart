import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/features/profile/profile_reads.dart';

UserExtras get _extras => const UserExtras({});

void _fill(String place, String key, Object value) =>
    Places.register(place, PlaceEntry(id: 'f_$place', data: {key: value}));

void main() {
  setUp(() {
    for (final p in [profileTiersPlace, profileNameLookPlace, profileAvatarOverlayPlace, profileIdLookPlace]) {
      Places.clearPlace(p);
    }
  });

  test('nobody fills the places: nothing is drawn', () {
    expect(ProfileTiers.of(_extras).senderPlate, '');
    expect(ProfileNameLook.of(_extras).exists, isFalse);
    expect(ProfileAvatarOverlay.of(_extras), isNull);
    expect(ProfileIdLook.of(_extras).color, '');
  });

  test('plain Map values are read, with no feature type', () {
    _fill(profileTiersPlace, 'read', (UserExtras e) => <String, Object?>{'senderPlate': 'a.png', 'receiverPlate': 'b.png'});
    _fill(profileNameLookPlace, 'read', (UserExtras e) => <String, Object?>{'emblem': 'v.png', 'nameColor': '#FF0000', 'grade': 3});
    _fill(profileAvatarOverlayPlace, 'read', (UserExtras e) => <String, Object?>{'url': 'f.svga', 'type': 'svga'});
    _fill(profileIdLookPlace, 'read', (UserExtras e) => <String, Object?>{'color': '#00FF00', 'animation': 'glow'});
    expect(ProfileTiers.of(_extras).receiverPlate, 'b.png');
    final look = ProfileNameLook.of(_extras);
    expect([look.exists, look.shimmers, look.grade, look.emblem], [true, true, 3, 'v.png']);
    expect(ProfileAvatarOverlay.of(_extras)!.type, 'svga');
    expect(ProfileIdLook.of(_extras).animation, 'glow');
  });

  test('name_look merges every filler: each value from the first that has it', () {
    Places.register(profileNameLookPlace, PlaceEntry(id: 'bag', order: 1, data: {'read': (UserExtras e) => <String, Object?>{'nameColor': '#FF0000'}}));
    Places.register(profileNameLookPlace, PlaceEntry(id: 'vip', order: 2, data: {'read': (UserExtras e) => <String, Object?>{'emblem': 'v.png', 'nameColor': '#00FF00', 'grade': 4}}));
    final look = ProfileNameLook.of(_extras);
    expect([look.exists, look.nameColor, look.emblem, look.grade], [true, '#FF0000', 'v.png', 4]);
  });
}
