import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/live/presentation/live_gift_transport.dart';
import 'package:general/src/features/room/presentation/gifts/transport/room_gift_transport.dart';

/// The gifts read a seat number under the key `seatOf`; the room and the live fill it with their own
/// answer, so a sheet opened over either still prints the number on a mic.
void main() {
  test('the audio room hands its seat answer to the gifts under seatOf', () {
    const room = RoomGiftTransport(placeId: '4021', ownerId: '7');
    final seen = PlaceGiftTransport(room.values);
    expect(room.values['seatOf'], isNotNull);
    expect(seen.seatOf('42'), room.seatNumberFor('42'));
  });

  test('the live stage hands its seat answer under seatOf: no numbered seats there', () {
    const live = LiveGiftTransport(placeId: '88123', ownerId: '7');
    expect(live.values['seatOf'], isNotNull);
    expect(PlaceGiftTransport(live.values).seatOf('42'), isNull);
  });
}
