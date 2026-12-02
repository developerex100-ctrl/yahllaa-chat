import 'package:flutter/widgets.dart';
import 'package:general/src/core/base/places.dart';

/// What a test seat map offers; [fillLuckySeats] puts it in the `lucky.seats`
/// place the way a room or a live broadcast does.
abstract class FakeSeats {
  GlobalKey? avatarKey(String userId);
  List<({int index, String occupant})> occupiedSeats();
  ({List<List<int>> rows, double seatSize})? gridFor(double screenWidth);
  GlobalKey? get hostAvatarKey;
  GlobalKey? get visitorsBarKey;
}

void fillLuckySeats(FakeSeats seats, {bool active = true}) {
  Places.register(
    'lucky.seats',
    PlaceEntry(id: 'test', data: {
      'active': () => active,
      'avatarKey': seats.avatarKey,
      'occupiedSeats': seats.occupiedSeats,
      'gridFor': seats.gridFor,
      'hostAvatarKey': () => seats.hostAvatarKey,
      'visitorsBarKey': () => seats.visitorsBarKey,
    }),
  );
}
