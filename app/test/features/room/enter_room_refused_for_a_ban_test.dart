// Owner rule 11-29: `enter_room` answers a person on the room's block list with 403 and `data.code = user_banned` (+ `kick_type`, `remaining_time`).
// The app reads a ban refusal by the TOP-LEVEL `code` only (BanNotice.fromResponse: the whole-app ban screen), so this room refusal - the code
// is inside `data` - must stay a plain refusal that carries the server's sentence: the entry screen then takes the person home and tells him why.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/ban_notice.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_events.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_states.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/room_params.dart';

const _kick = 'You were kicked from the room, 5 minute(s) remaining';

Map<String, dynamic> _body(String message, Map<String, dynamic> data) => {'status': false, 'message': message, 'data': data};

DioException _refusal(Map<String, dynamic> body) {
  final ro = RequestOptions(path: '/api/rooms/enter_room');
  return DioException(requestOptions: ro, response: Response(requestOptions: ro, statusCode: 403, data: body), type: DioExceptionType.badResponse);
}

class _Repo extends Fake implements RoomCoreRepository {
  _Repo(this.error);
  final NetworkExceptions error;
  @override
  ResultFuture<BaseResponse<EnterRoomModel>> enterRoom(EnterRoomParameter parameter) async => Left(error);
}

void main() {
  final kickBody = _body(_kick, {'remaining_time': 300, 'kick_type': 'kick', 'code': 'user_banned'});
  final banBody = _body('You are banned from this room', {'kick_type': 'ban', 'code': 'user_banned'});

  test('the room refusal is not the whole-app ban: no ban notice is read from it', () {
    expect(BanNotice.fromResponse(403, kickBody), isNull);
    expect(BanNotice.fromResponse(403, banBody), isNull);
    // while the real account ban (top-level code) still is one
    expect(BanNotice.fromResponse(403, {'code': 'user_banned', 'message': 'x', 'ban': {'scope': 'account'}}), isNotNull);
  });

  test('it maps to a plain refusal that carries the server sentence of the kick and of the ban', () {
    final kick = NetworkExceptions.getDioException(_refusal(kickBody));
    final ban = NetworkExceptions.getDioException(_refusal(banBody));
    expect(kick, isNot(isA<UserBanned>()));
    expect(ban, isNot(isA<UserBanned>()));
    expect(NetworkExceptions.getErrorMessage(kick), contains('5 minute(s) remaining'));
    expect(NetworkExceptions.getErrorMessage(ban), contains('banned from this room'));
  });

  testWidgets('the entry bloc turns it into the error state the entry screen handles (home, room exited, the message in a dialog)', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    final bloc = RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo(NetworkExceptions.getDioException(_refusal(kickBody)))));
    addTearDown(bloc.close);
    final states = <RoomHandlerStates>[];
    bloc.stream.listen(states.add);

    bloc.add(EnterRoomEvent(ctx, isVip: 0, roomId: '5', roomPassword: ''));
    await tester.pump(const Duration(milliseconds: 50));

    final error = states.whereType<EnterRoomErrorMessageState>().single;
    expect(error.errorMessage, contains('5 minute(s) remaining'));
  });
}
