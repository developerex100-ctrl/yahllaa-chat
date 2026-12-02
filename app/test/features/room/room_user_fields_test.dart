import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/components/utd_stream/room_user_fields.dart';

void main() {
  tearDown(() => MyDataModel.getInstance().clearInstance());

  test('the room fields are read from what the server sent, by the room', () {
    final me = MyDataModel.fromJson({
      'id': 5,
      'room': {'id': 9, 'room_name': 'Night', 'room_cover': 'c.png'},
      'change_room_effect': {'show_git': false, 'show_entrance': true, 'show_announcement': true},
      'now_room': {'id': 3, 'room_name': 'Now'},
    });
    expect(me.myRoomData?.id, 9);
    expect(me.myRoomData?.name, 'Night');
    expect(me.roomEffects?.showGift, isFalse);
    expect(me.nowRoom?.id, 3);
  });

  test('a user without those fields has none, never a default room', () {
    final me = MyDataModel.fromJson({'id': 6});
    expect(me.myRoomData, isNull);
    expect(me.roomEffects, isNull);
    expect(me.nowRoom, isNull);
  });

  test('the effects the dialog switches stay switched while the answer is the same one', () {
    MyDataModel.fromJson({
      'id': 7,
      'change_room_effect': {'show_git': true, 'show_entrance': true, 'show_announcement': true},
    });
    MyDataModel.getInstance().roomEffects!.showGift = false;
    // another answer that does not repeat the key keeps the held object
    MyDataModel.fromJson({'id': 7, 'name': 'x'});
    expect(MyDataModel.getInstance().roomEffects?.showGift, isFalse);
    // an answer that repeats it replaces it
    MyDataModel.fromJson({
      'id': 7,
      'change_room_effect': {'show_git': true, 'show_entrance': true, 'show_announcement': true},
    });
    expect(MyDataModel.getInstance().roomEffects?.showGift, isTrue);
  });
}
