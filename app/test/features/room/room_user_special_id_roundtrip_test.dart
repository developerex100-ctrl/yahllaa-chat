import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';

/// A special-ID holder in a room. The room list reads `id_image` and
/// `special_id` (user_in_room_model.dart fromMap), but the participant record a
/// client publishes about itself (`toMap`) wrote `id_image` and NOT
/// `special_id`, so after one round trip the id was gone from the model.
void main() {
  test('what the server sends for a special-ID holder is read', () {
    final user = UserInRoomModel.fromMap(const {
      'id': 4900766,
      'name': 'Utd Steam',
      'uid': '888888',
      'id_image': 'images/ids/888888.png',
      'special_ware_id': 17,
    });
    expect(user.uid, '888888');
    expect(user.idImage, 'images/ids/888888.png');
    expect(user.specialId, 17);
  });

  test('toMap keeps the special ID so another client reads it back', () {
    const user = UserInRoomModel(
      id: 1,
      name: 'x',
      uid: '888888',
      idImage: 'images/ids/888888.png',
      specialId: 17,
    );
    final back = UserInRoomModel.fromMap(user.toMap());
    expect(back.idImage, 'images/ids/888888.png');
    expect(back.specialId, 17,
        reason: 'special_id was missing from toMap: lost after one round trip');
    expect(back.uid, '888888');
  });

  test('an ordinary user stays ordinary', () {
    final user = UserInRoomModel.fromMap(const {'id': 2, 'name': 'y', 'uid': '123'});
    expect(user.idImage, '');
    expect(user.specialId, 0);
    expect(UserInRoomModel.fromMap(user.toMap()).specialId, 0);
  });
}
