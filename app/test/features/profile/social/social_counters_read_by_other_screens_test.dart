import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The screens of other features (rooms, live, themes) that draw the social counters ask the `social.relations` place first, so a
/// build without the profile draws no counter (or a zero) for followers, following, friends or visitors.
void main() {
  // Every screen that reads a social counter key checks `social.relations` first.
  test('each screen of another feature that reads a social counter checks social.relations', () {
    const screens = [
      'lib/src/features/profile/me_looks/grid/grid_header.dart',
      'lib/src/features/profile/me_looks/chips/chips_header.dart',
      'lib/src/features/room/presentation/component/profile/new_profile_body.dart',
      'lib/src/features/live/presentation/profile/live_new_profile_body.dart',
    ];
    final counter = RegExp(r"number_of_fans|number_of_followings|number_of_friends|profile_visitors|numberOfFriends|numberOfFollowings");
    for (final path in screens) {
      final src = File(path).readAsStringSync();
      final reads = counter.allMatches(src).length;
      final guards = "PlaceActions.available('social.relations')".allMatches(src).length;
      expect(reads, greaterThan(0), reason: '$path no longer reads a counter: drop it from this list');
      expect(guards, greaterThan(0), reason: '$path reads a social counter without checking social.relations');
    }
  });

  // Each unguarded counter would draw a zero: the two room/live cards put the guard right before each counter column.
  test('the room and live profile cards guard both of their counter columns', () {
    for (final path in [
      'lib/src/features/room/presentation/component/profile/new_profile_body.dart',
      'lib/src/features/live/presentation/profile/live_new_profile_body.dart',
    ]) {
      final src = File(path).readAsStringSync().replaceAll('\r\n', '\n');
      final guarded = RegExp(r"if \(PlaceActions\.available\('social\.relations'\)( && widget\.userData\.numberOfFriends != null)?\)\s*Column\(\s*children: \[\s*TextWidget\(\s*widget\.userData\.numberOf(Friends|Followings)")
          .allMatches(src)
          .length;
      expect(guarded, 2, reason: path);
    }
  });
}
