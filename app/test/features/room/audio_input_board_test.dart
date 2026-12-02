import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_button/audio_input_board.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';

/// app#360 card 4f: the audio room's message board reads the room from the
/// shared session; that is the very room RoomData answers with, at every moment.
void main() {
  tearDown(RoomSession.instance.reset);

  test('the board binds the same room id RoomData reports, as the room changes',
      () {
    final board = AudioInRoomMessageInputBoard();

    RoomData.instance.room = EnterRoomModel(id: 41, ownerId: 1);
    expect(board.roomIdResolver(), RoomData.instance.room.id.toString());
    expect(board.roomIdResolver(), '41');

    RoomData.instance.room = EnterRoomModel(id: 42, ownerId: 1);
    expect(board.roomIdResolver(), '42');
    expect(board.roomIdResolver(), RoomData.instance.room.id.toString());
  });

  test('a room set on the session is the one the board sends to', () {
    RoomSession.instance.room = EnterRoomModel(id: 77, ownerId: 3);
    expect(AudioInRoomMessageInputBoard().roomIdResolver(), '77');
    expect(RoomData.instance.room.id, 77);
  });

  test('with no controller the board has nobody to mention and nothing banned',
      () async {
    final board = AudioInRoomMessageInputBoard();
    expect(board.chatBannedResolver(), isNull);
    expect(await board.participantIds().first, isEmpty);
  });
}
