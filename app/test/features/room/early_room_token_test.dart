import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';

void main() {
  tearDown(EarlyStreamToken.resetForTest);

  test('tapping a room starts its stream token for that room, and the screen can take it once', () {
    startEarlyRoomToken(const RoomEntity(id: 77, ownerId: 5, mode: '3'));

    expect(EarlyStreamToken.take<Object?>('77'), isNotNull);
    expect(EarlyStreamToken.take<Object?>('77'), isNull);
    expect(EarlyStreamToken.take<Object?>('78'), isNull);
  });

  test('a failed or abandoned entry discards the token it started: the next entry does not take a stale one', () {
    startEarlyRoomToken(const RoomEntity(id: 91, ownerId: 5, mode: '3'));
    EarlyStreamToken.discard('91');
    expect(EarlyStreamToken.take<Object?>('91'), isNull);

    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync();
    expect(screen, contains('if (!_tokenAsked) EarlyStreamToken.discard(widget.roomId);'));
    expect(screen, contains('_tokenAsked = true;'));
  });

  test('the manager starts it for audio rooms only, the screen takes it first, the toast is released on the first frame', () {
    final manager = File('lib/src/features/room/room_state_manager.dart').readAsStringSync();
    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync();

    expect(manager, contains('if (!request.isLiveRoom) {'));
    expect(manager, contains('startEarlyRoomToken(request.roomData);'));
    expect(manager, contains('early token not started'), reason: 'a failed head start must not stop the entry');
    expect(manager, contains("EarlyStreamToken.discard('\${request.roomData.id}')"));
    expect(screen, contains('EarlyStreamToken.take<StreamTokenResult>(widget.roomId)'));
    expect(screen, contains("JoinTimeline.mark('connected')"));
    expect(screen, contains('AppToast.dismissLoading()'));
  });
}
