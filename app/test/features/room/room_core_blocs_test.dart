import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_events.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_states.dart';
import 'package:general/src/features/room/engine/admins/admin_room_bloc.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/features/room/room_params.dart';

class _Ctx extends Fake implements BuildContext {}

class _Repo extends Fake implements RoomCoreRepository {
  _Repo(this.answer);
  final ResultFuture<BaseResponse<EnterRoomModel>> Function() answer;
  EnterRoomParameter? asked;

  @override
  ResultFuture<BaseResponse<EnterRoomModel>> enterRoom(
    EnterRoomParameter parameter,
  ) {
    asked = parameter;
    return answer();
  }
}

/// app#360 card 3: the entering bloc and the admins bloc live in room_core and
/// ask only the narrow RoomCoreRepository / a fetcher, so the live broadcast
/// can use them without the audio room's repository.
void main() {
  RoomHandlerEvents enter() => EnterRoomEvent(_Ctx(),
      isVip: 1, roomId: '42', roomPassword: 'pw');

  test('entering: loading then the room, and the parameters reach the repo',
      () async {
    final room = EnterRoomModel(roomName: 'r');
    final repo = _Repo(() async => Right(
        BaseResponse<EnterRoomModel>(success: true, message: '', data: room)));
    final bloc = RoomHandlerBloc(enterRoomUC: EnterRoomUC(repo));
    final seen = <Type>[];
    final sub = bloc.stream.listen((s) => seen.add(s.runtimeType));
    bloc.add(enter());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(seen, [EnterRoomLaoding, EnterRoomSuccesMessageState]);
    expect((bloc.state as EnterRoomSuccesMessageState).room, room);
    expect(repo.asked?.roomId, '42');
    expect(repo.asked?.roomPassword, 'pw');
    expect(repo.asked?.isVip, 1);
    await sub.cancel();
    await bloc.close();
  });

  test('entering: a failure from the repository is an error state', () async {
    final repo = _Repo(() async => const Left(RequestCancelled()));
    final bloc = RoomHandlerBloc(enterRoomUC: EnterRoomUC(repo));
    bloc.add(enter());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state, isA<EnterRoomErrorMessageState>());
    await bloc.close();
  });

  test('entering: a success with no body is an error, not a hang', () async {
    final repo = _Repo(() async => const Right(
        BaseResponse<EnterRoomModel>(success: true, message: '', data: null)));
    final bloc = RoomHandlerBloc(enterRoomUC: EnterRoomUC(repo));
    bloc.add(enter());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state, isA<EnterRoomErrorMessageState>());
    await bloc.close();
  });

  test('admins: the list comes from the fetcher the feature hands in',
      () async {
    String? asked;
    final bloc = AdminRoomBloc(
      fetchAdmins: ({required ownerId, required roomId}) async {
        asked = '$ownerId/$roomId';
        return const <UserEntity>[];
      },
    );
    bloc.add(GetAdminsEvent(ownerId: '7', roomId: '9', isLoading: true));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked, '7/9');
    await bloc.close();
  });
}
