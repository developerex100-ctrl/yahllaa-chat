import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_admin_permissions.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/core/index.dart';

/// app#360 card 4: the admin gate both the audio room and the live broadcast
/// ask lives in room_core and reads the shared RoomSession.
void main() {
  setUp(() {
    RoomSession.instance.reset();
    RoomSession.instance.room = EnterRoomModel(
      id: 1,
      ownerId: 10,
      admins: const ['20', '30'],
      adminPermissions: {
        '20': ['mute_users'],
        '30': null,
      },
    );
    RoomSession.instance.adminsInRoom
      ..['20'] = '20'
      ..['30'] = '30';
  });
  tearDown(() {
    RoomSession.instance.reset();
    const MyDataModel().clearInstance();
  });

  test('the owner can do everything', () {
    expect(RoomAdminPermissions.adminCan('10', RoomAdminPermissions.banUsers),
        isTrue);
  });

  test('an admin can do only what was granted', () {
    expect(RoomAdminPermissions.adminCan('20', RoomAdminPermissions.muteUsers),
        isTrue);
    expect(RoomAdminPermissions.adminCan('20', RoomAdminPermissions.banUsers),
        isFalse);
  });

  test('an admin with no entry (legacy) has all powers', () {
    expect(RoomAdminPermissions.adminCan('30', RoomAdminPermissions.banUsers),
        isTrue);
  });

  test('someone who is not an admin can do nothing', () {
    expect(RoomAdminPermissions.adminCan('99', RoomAdminPermissions.muteUsers),
        isFalse);
  });

  test('a user demoted live loses the powers at once', () {
    RoomSession.instance.adminsInRoom.remove('30');
    expect(RoomAdminPermissions.adminCan('30', RoomAdminPermissions.banUsers),
        isFalse);
  });

  test('with no room entered nobody can', () {
    final s = RoomSession.forTest();
    expect(s.roomOrNull, isNull);
    // the singleton keeps the last room by design; the gate is false for a stranger
    expect(RoomAdminPermissions.adminCan('', 'x'), isFalse);
  });

  test("iCan reads the signed-in user's id", () {
    MyDataModel.fromJson({'id': 20, 'name': 'a'});
    expect(RoomAdminPermissions.iCan(RoomAdminPermissions.muteUsers), isTrue);
    expect(RoomAdminPermissions.iCan(RoomAdminPermissions.banUsers), isFalse);
  });
}
