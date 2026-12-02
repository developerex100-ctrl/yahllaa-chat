import 'package:general/src/core/base/places.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_seat_map.dart';
import 'package:general/src/components/utd_stream/user_avatars.dart';

class _Seats implements RoomSeatMap {
  final key = GlobalKey();
  @override
  GlobalKey? get hostAvatarKey => null;
  @override
  GlobalKey? get visitorsBarKey => null;
  @override
  GlobalKey? avatarKey(String userId) => userId == '7' ? key : null;
  @override
  List<({int index, String occupant})> occupiedSeats() =>
      [(index: 2, occupant: '7')];
  @override
  ({List<List<int>> rows, double seatSize})? gridFor(double w) =>
      (rows: [[1, 2]], seatSize: w / 4);
}

class _Avatars implements UserAvatars {
  @override
  String? cachedImage(int id) => id == 1 ? 'a.png' : null;
  @override
  Future<Map<int, String>> imagesByIds(List<int> ids) async =>
      {for (final i in ids) i: '$i.png'};
}

void main() {
  tearDown(() {
    RoomSeatMaps.clear();
    UserAvatarSources.clear();
    Places.clearPlace('room.stage');
  });

  group('room.stage exiting', () {
    test('false with no room installed', () {
      expect(Places.flag('room.stage', 'exiting'), isFalse);
    });
    test('follows the probe the room sets', () {
      var exiting = true;
      Places.register('room.stage', PlaceEntry(id: 'room', feature: 'voice_rooms', data: {'exiting': () => exiting}));
      expect(Places.flag('room.stage', 'exiting'), isTrue);
      exiting = false;
      expect(Places.flag('room.stage', 'exiting'), isFalse);
    });
  });

  group('RoomSeatMaps', () {
    test('none is a safe empty map', () {
      expect(RoomSeatMaps.available, isFalse);
      expect(RoomSeatMaps.current.avatarKey('7'), isNull);
      expect(RoomSeatMaps.current.occupiedSeats(), isEmpty);
      expect(RoomSeatMaps.current.gridFor(400), isNull);
    });
    test('provide, replace and clear', () {
      final a = _Seats();
      RoomSeatMaps.provide(a);
      expect(RoomSeatMaps.available, isTrue);
      expect(RoomSeatMaps.current.avatarKey('7'), a.key);
      expect(RoomSeatMaps.current.occupiedSeats().single.occupant, '7');
      expect(RoomSeatMaps.current.gridFor(400)!.seatSize, 100);
      final b = _Seats();
      RoomSeatMaps.provide(b);
      expect(RoomSeatMaps.current.avatarKey('7'), b.key);
      RoomSeatMaps.clear();
      expect(RoomSeatMaps.available, isFalse);
      expect(RoomSeatMaps.current.avatarKey('7'), isNull);
    });
  });

  group('UserAvatarSources', () {
    test('none knows nobody and resolves nothing', () async {
      expect(UserAvatarSources.available, isFalse);
      expect(UserAvatarSources.current.cachedImage(1), isNull);
      expect(await UserAvatarSources.current.imagesByIds([1, 2]), isEmpty);
    });
    test('provide, replace and clear', () async {
      UserAvatarSources.provide(_Avatars());
      expect(UserAvatarSources.available, isTrue);
      expect(UserAvatarSources.current.cachedImage(1), 'a.png');
      expect(await UserAvatarSources.current.imagesByIds([3]), {3: '3.png'});
      UserAvatarSources.clear();
      expect(UserAvatarSources.available, isFalse);
    });
  });
}
