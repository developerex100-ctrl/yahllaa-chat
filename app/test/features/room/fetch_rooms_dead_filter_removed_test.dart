import 'package:general/src/features/room/room_end_points.dart';
// backend#174 (app side, owner decision 09-29): `class_id`/`type_id` were
// query params on `RoomEndPoints.fetchRooms` that `RoomRepository::all()` never
// read on the backend — no UI ever populated them either
// (`RoomsParameterUC` never carried a classId/typeId), so the app was always
// sending two dead params. Removed from the URL builder; this pins the
// contract so nobody re-adds a filter param the backend silently ignores
// without also confirming the backend reads it.
import 'package:flutter_test/flutter_test.dart';

import 'package:general/src/features/room/room_end_points.dart';

void main() {
  test('fetchRooms no longer sends the dead class_id/type_id params', () {
    final url = RoomEndPoints.fetchRooms(
      countryId: 20,
      search: 'lounge',
      filter: 'hot',
      page: 2,
    );

    expect(url, isNot(contains('class_id')));
    expect(url, isNot(contains('type_id')));
    expect(url, contains('country_id=20'));
    expect(url, contains('search=lounge'));
    expect(url, contains('filter=hot'));
    expect(url, contains('page=2'));
  });
}
