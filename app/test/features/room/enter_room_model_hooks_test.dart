import 'package:general/src/features/charizma/presentation/charisma_visibility.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/enter_room_hooks.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_extra_data_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_levels_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/reset_charisma_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/start_charisma_uc.dart';
import 'package:general/src/features/charizma/presentation/bloc/charisma_bloc.dart';
import 'package:general/src/features/charizma/presentation/enter_room_charisma.dart';
import 'package:general/src/features/room/presentation/manager/room_mode/room_mode_cubit.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';

class _Start extends Fake implements StartCharismaUC {}

class _Reset extends Fake implements ResetCharismaUC {}

class _Extra extends Fake implements GetCharismaExtraDataUC {}

class _Levels extends Fake implements GetCharismaLevelsUC {}

/// live-room separation, G3a: the entered-room model lives in room_core and
/// parsing it never reaches the audio room's state. The audio room's reaction
/// (charisma visibility + seeded badges) is a hook it registers.
void main() {
  const json = {
    'id': 7,
    'owner_id': 9,
    'room_name': 'r',
    'charisma_status': true,
  };

  setUp(EnterRoomHooks.clear);
  tearDown(() async {
    EnterRoomHooks.clear();
    await di.reset();
  });

  test('parsing an enter-room answer needs no audio room and no container', () {
    final room = EnterRoomModel.fromJson(Map<String, dynamic>.of(json));
    expect(room.id, 7);
    expect(room.ownerId, 9);
    expect(room.roomName, 'r');
  });

  test('the registered hook sees each parsed payload; a new one replaces it',
      () {
    final seen = <String>[];
    EnterRoomHooks.provide((j) => seen.add('a${j['id']}'));
    EnterRoomModel.fromJson(Map<String, dynamic>.of(json));
    EnterRoomHooks.provide((j) => seen.add('b${j['id']}'));
    EnterRoomModel.fromJson(Map<String, dynamic>.of(json));
    expect(seen, ['a7', 'b7']);
  });

  test('the audio room still shows its charisma layer after an enter-room',
      () async {
    final overlay = RoomOverlayCubit();
    di.registerSingleton<RoomOverlayCubit>(overlay);
    di.registerSingleton<CharismaBloc>(CharismaBloc(
      startCharismaUC: _Start(),
      resetCharismaUC: _Reset(),
      getCharismaExtraDataUC: _Extra(),
      getCharismaLevelsUC: _Levels(),
    ));
    EnterRoomHooks.provide(applyEnterRoomCharisma);
    CharismaVisibility.visible.value = false;

    EnterRoomModel.fromJson(Map<String, dynamic>.of(json));
    await Future<void>.delayed(Duration.zero);

    expect(CharismaVisibility.visible.value, isTrue);
    expect(overlay.state.showCharisma, isTrue);
  });

  test('the charisma module registers the charisma hook at startup', () {
    final src = File('lib/src/features/charizma/charizma_module.dart').readAsStringSync();
    expect(src, contains('EnterRoomHooks.provide(applyEnterRoomCharisma)'));
  });
}
