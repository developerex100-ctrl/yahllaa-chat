import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_user_profile.dart';
import 'package:general/src/features/live/engine/models/stream_model.dart' as lc;
import 'package:general/src/features/live/engine/live_user_profile.dart' as lc;
import 'package:general/src/features/live/presentation/widgets/live_stream_settings_page.dart';
import 'package:general/src/features/room/presentation/component/profile/user_room_profile.dart';
import 'package:general/src/features/room/presentation/room_user_profile_impl.dart';

class _Recording implements RoomUserProfiles {
  final roles = <String>[];
  @override
  Widget profile({required String userId, required EnterRoomModel roomData}) =>
      Text('profile $userId');
  @override
  Future<void> changeRole({
    required String id,
    required String name,
    required String role,
  }) async =>
      roles.add('$id:$role');
}

class _LiveRecording implements lc.LiveUserProfiles {
  final roles = <String>[];
  @override
  Widget profile({required String userId, required lc.StreamModel roomData}) =>
      Text('profile $userId');
  @override
  Future<void> changeRole({
    required String id,
    required String name,
    required String role,
  }) async =>
      roles.add('$id:$role');
}

/// The live broadcast shows the room's person panel and changes roles through a
/// base port, never by importing the room's profile files.
void main() {
  tearDown(RoomUserProfilePort.clear);

  test('with no room build the panel is empty and a role change does nothing', () async {
    expect(RoomUserProfilePort.available, isFalse);
    expect(
      RoomUserProfilePort.current.profile(userId: '1', roomData: EnterRoomModel()),
      isA<SizedBox>(),
    );
    await RoomUserProfilePort.current.changeRole(id: '1', name: 'a', role: 'admin');
  });

  test('a provided room is what the callers get, and clear() takes it away', () async {
    final rec = _Recording();
    RoomUserProfilePort.provide(rec);
    expect(RoomUserProfilePort.available, isTrue);
    await RoomUserProfilePort.current.changeRole(id: '7', name: 'n', role: 'audience');
    expect(rec.roles, ['7:audience']);
    RoomUserProfilePort.clear();
    expect(RoomUserProfilePort.available, isFalse);
  });

  test('the room module provides its implementation', () {
    final module = File('lib/src/features/room/room_module.dart').readAsStringSync();
    expect(module, contains('RoomUserProfilePort.provide(const RoomUserProfilesImpl())'));
    expect(const RoomUserProfilesImpl(), isA<RoomUserProfiles>());
  });

  test('no live file imports the room profile or role helper any more', () {
    final offenders = <String>[];
    for (final f in Directory('lib/src/features/live')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      if (src.contains('component/profile/user_room_profile.dart') ||
          src.contains('component/profile/component/utd_role_helper.dart')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });

  test('the room implementation hands the panel the same user and room', () {
    final room = EnterRoomModel();
    final w = const RoomUserProfilesImpl().profile(userId: '42', roomData: room);
    expect(w, isA<UserRoomProfile>());
    expect((w as UserRoomProfile).userId, '42');
    expect(identical(w.roomData, room), isTrue);
  });

  test('the room implementation passes id, name and role to the role change', () async {
    final calls = <String>[];
    final impl = RoomUserProfilesImpl(
      roleChanger: ({required id, required name, required role}) async =>
          calls.add('$id|$name|$role'),
    );
    await impl.changeRole(id: '5', name: 'Sara', role: 'audience');
    await impl.promote('6', 'Omar');
    await impl.demote('7', 'Lina');
    expect(calls, ['5|Sara|audience', '6|Omar|admin', '7|Lina|audience']);
  });

  test('the live manager switch demotes an admin and promotes anybody else', () async {
    final rec = _LiveRecording();
    lc.LiveUserProfilePort.provide(rec);
    addTearDown(lc.LiveUserProfilePort.clear);
    await toggleLiveAdmin('1', 'a', true);
    await toggleLiveAdmin('2', 'b', false);
    expect(rec.roles, ['1:audience', '2:admin']);
  });
}
