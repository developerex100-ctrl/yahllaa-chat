import 'package:general/src/features/profile/first_info/first_info_places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/profile/profile_module.dart';
import 'package:get_it/get_it.dart';

/// The rest of the app reads the profile's country, flag, follow, block, friends and UID code only by these place
/// keys; the module fills them all, each one for the `profile` feature (closing the profile in the panel closes them).
void main() {
  late GetIt di;

  setUp(() {
    di = GetIt.asNewInstance();
    Places.clear();
    notificationRoutes.clear();
    ProfileModule().registerDependencies(di);
  });

  tearDown(() {
    Places.clear();
    notificationRoutes.clear();
  });

  PlaceEntry only(String place, String id) {
    final entry = Places.entry(place, id);
    expect(entry, isNotNull, reason: '$place/$id is not filled');
    return entry!;
  }

  test('the follow, relations, blocks and friends places are filled by profile and answer calls', () {
    for (final place in ['social.follow', 'social.relations', 'social.blocks', 'social.friends']) {
      final entry = only(place, 'social');
      expect(entry.feature, 'profile', reason: place);
      expect(entry.get<Function>('call'), isNotNull, reason: '$place has no call');
    }
    expect(only('social.friends', 'social').data.keys, containsAll(['feed', 'loaded']));
  });

  test('the country picker offers selected, mine, items and call', () {
    final entry = only('country.picker', 'country');
    expect(entry.feature, 'profile');
    for (final key in ['selected', 'mine', 'items', 'call']) {
      expect(entry.data[key], isNotNull, reason: 'country.picker has no $key');
    }
  });

  test('the user flag and the country call are filled by profile', () {
    for (final place in ['user.flag']) {
      final entry = only(place, 'country');
      expect(entry.feature, 'profile', reason: place);
      expect(entry.get<Function>('builder'), isNotNull, reason: '$place has no builder');
    }
    final country = only('user.country', 'country');
    expect(country.feature, 'profile');
    expect(country.get<Function>('call'), isNotNull);
  });

  test('the sign-up form gets the birthday and the country fields, in that order, both from profile', () {
    final fields = Places.entries(profileInfoFieldsPlace);
    expect(fields.map((e) => e.id), ['birthday', 'country']);
    expect(fields.map((e) => e.feature).toSet(), {'profile'});
    for (final e in fields) {
      expect(e.get<Function>('builder'), isNotNull, reason: e.id);
    }
  });

  test('the public number of a user is named by profile', () {
    final entry = only(publicIdPlace, 'uid');
    expect(entry.feature, 'profile');
    expect(entry.get<Function>('identity'), isNotNull);
    expect(entry.get<Function>('line'), isNotNull);
  });

  test('the two social push routes are profile\'s', () {
    for (final id in ['follow', 'visit-profile']) {
      final route = notificationRouteFor(id);
      expect(route, isNotNull, reason: id);
      expect(route!.feature, 'profile', reason: id);
    }
  });
}
