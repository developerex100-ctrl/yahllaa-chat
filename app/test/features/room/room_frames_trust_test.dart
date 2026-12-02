import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/room.dart' show EnterRoomModel, RoomData;
import 'package:general/src/features/room/engine/room_frame_trust.dart';

/// Review (yousef): a frame that changes what the whole room shows (kickout, kickUserfromMic, isCommentsClosed, changeBackground, updateAdmins, roomPassword) was obeyed
/// by every client whoever published it. The first fix judged the sender by his ROLE in the engine's participant metadata, which every participant writes himself
/// (`canUpdateOwnMetadata`): a member could claim `role: host`. Now the sender is judged against the server's own lists: the owner of the room and the admins the
/// server named. A member whose metadata says anything is a member.
void main() {
  CategorizedMessage frame(String type, {bool fromServer = false, String? sender}) =>
      CategorizedMessage(messageType: type, payload: const {}, fromServer: fromServer, senderIdentity: sender);

  const owner = '10';
  bool isAdmin(String id) => id == '20';

  group('a moderation frame', () {
    test('from an ordinary member is dropped, whatever he claims in his metadata', () {
      for (final who in ['30', '40', '999']) {
        expect(roomFrameFromModerator(frame('kickout', sender: who), ownerId: owner, isAdmin: isAdmin), isFalse, reason: who);
      }
    });

    test('with no sender at all is dropped', () {
      expect(roomFrameFromModerator(frame('kickout'), ownerId: owner, isAdmin: isAdmin), isFalse);
      expect(roomFrameFromModerator(frame('kickout', sender: ''), ownerId: owner, isAdmin: isAdmin), isFalse);
    });

    test('from the server, the owner of the room or an admin the server named is obeyed', () {
      expect(roomFrameFromModerator(frame('kickout', fromServer: true), ownerId: owner, isAdmin: isAdmin), isTrue);
      expect(roomFrameFromModerator(frame('isCommentsClosed', sender: '10'), ownerId: owner, isAdmin: isAdmin), isTrue);
      expect(roomFrameFromModerator(frame('isCommentsClosed', sender: '20'), ownerId: owner, isAdmin: isAdmin), isTrue);
    });

    test('with no owner known nobody is the owner', () {
      expect(roomFrameFromModerator(frame('kickout', sender: '10'), ownerId: '', isAdmin: (_) => false), isFalse);
    });
  });

  group('the admins list', () {
    test('an admin or a member cannot change it; the owner and the server can', () {
      expect(roomFrameFromHost(frame('updateAdmins', sender: '20'), ownerId: owner), isFalse);
      expect(roomFrameFromHost(frame('updateAdmins', sender: '30'), ownerId: owner), isFalse);
      expect(roomFrameFromHost(frame('updateAdmins', sender: '10'), ownerId: owner), isTrue);
      expect(roomFrameFromHost(frame('updateAdmins', fromServer: true), ownerId: owner), isTrue);
    });
  });

  group("the admins the gate trusts are the server's list, not what a _role_change says", () {
    tearDown(() {
      RoomData.instance.adminsInRoom.clear();
      RoomData.instance.trustedAdmins.clear();
      RoomData.instance.room = EnterRoomModel();
    });

    test('a member who puts himself among the admins (a _role_change for himself) and then kicks, or changes the background, is dropped', () {
      RoomData.instance.room = EnterRoomModel(id: 1, ownerId: 10);
      // what the engine's `_role_change` does when a member publishes one for himself: the kit takes it from anybody and the room puts the identity in adminsInRoom
      RoomData.instance.adminsInRoom['30'] = '30';

      expect(roomFrameFromModerator(frame('kickout', sender: '30')), isFalse);
      expect(roomFrameFromModerator(frame('changeBackground', sender: '30')), isFalse);
      expect(roomFrameFromModerator(frame('isCommentsClosed', sender: '30')), isFalse);
      expect(roomFrameFromHost(frame('updateAdmins', sender: '30')), isFalse);
    });

    test('an admin the server named (enter-room or updateAdmins) is trusted, and the owner of the room is', () {
      RoomData.instance.room = EnterRoomModel(id: 1, ownerId: 10);
      RoomData.instance.trustedAdmins.add('20');

      expect(roomFrameFromModerator(frame('kickout', sender: '20')), isTrue);
      expect(roomFrameFromModerator(frame('kickout', sender: '10')), isTrue);
      expect(roomFrameFromModerator(frame('kickout', sender: '30')), isFalse);
    });

    test('a reconnect does not bring back an admin the server removed: the old enter-room snapshot is not re-added to the trusted list', () {
      final src = File('lib/src/features/room/presentation/room_controller.dart').readAsStringSync();
      final from = src.indexOf('void seedAdminsFromEnterRoom');
      expect(from, isNonNegative);
      final body = src.substring(from, from + 1800);
      // the trusted list is filled only when this is not a merge (a reconnect)
      final i = body.indexOf('trustedAdmins');
      expect(i, isNonNegative);
      expect(body.substring(body.lastIndexOf('if (!merge)', i), i), contains('if (!merge)'));
      expect(RegExp(r'trustedAdmins\s*\.addAll').hasMatch(body) || RegExp(r'\.\.addAll\(admins\)').hasMatch(body), isTrue);
      // and an admin the server's updateAdmins removed stays out
      RoomData.instance.trustedAdmins.addAll(['20', '30']);
      RoomData.instance.trustedAdmins.remove('30'); // updateAdmins without him
      expect(roomFrameFromModerator(frame('kickout', sender: '30'), ownerId: '10'), isFalse);
      expect(roomFrameFromModerator(frame('kickout', sender: '20'), ownerId: '10'), isTrue);
    });

    test('the role-change listener never writes the trusted list', () {
      final src = File('lib/src/features/room/presentation/room_controller.dart').readAsStringSync();
      final from = src.indexOf('roleChangeStream.listen');
      expect(from, isNonNegative);
      final block = src.substring(from, from + 400);
      expect(block, isNot(contains('trustedAdmins')));
    });
  });

  test('the trust never reads the engine participant metadata (the role a participant writes himself)', () {
    final src = File('lib/src/features/room/engine/room_frame_trust.dart').readAsStringSync();
    expect(src, isNot(contains('getParticipantRole')));
    expect(src, isNot(contains('participantRoles')));
    expect(src, isNot(contains('RoleOf')));
  });

  test('every one of these frames is gated in its handler, and the processor passes the publisher to the handler', () {
    final state = File('lib/src/features/room/presentation/rtm_handler/handlers/room_state_message_handler.dart').readAsStringSync();
    final user = File('lib/src/features/room/presentation/rtm_handler/handlers/user_message_handler.dart').readAsStringSync();
    String caseBody(String src, String label) {
      final i = src.indexOf(label);
      expect(i, isNonNegative, reason: label);
      return src.substring(i, i + 160);
    }

    for (final c in ['case changeBackground:', 'case "isCommentsClosed":', 'case "roomPassword":']) {
      expect(caseBody(state, c), contains('roomFrameFromModerator(msg)'), reason: c);
    }
    expect(caseBody(state, 'case "updateAdmins":'), contains('roomFrameFromHost(msg)'));
    for (final c in ['case "kickUserfromMic":', 'case kicKout:', 'case "unableToUPMicrophone":']) {
      expect(caseBody(user, c), contains('roomFrameFromModerator(msg)'), reason: c);
    }
    final processor = File('lib/src/features/room/engine/room_message_processor.dart').readAsStringSync();
    expect(processor, contains('senderIdentity: raw.senderIdentity'));
  });

  test('the app no longer publishes the comments lock itself: the server does', () {
    final bg = File('lib/src/features/room/presentation/component/widgets/background_widget.dart').readAsStringSync();
    expect(bg, isNot(contains('isCommentsClosed')));
  });
}
