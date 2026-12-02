import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:utd_audio_room_kit/src/core/room_manager.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';
import 'package:utd_media_client/utd_media_client.dart' show Participant;

class _Mode extends ValueNotifier<String?> {
  _Mode() : super(null);
  bool get listened => hasListeners;
}

class _Seats implements UTDSeatController {
  @override
  final _Mode modeId = _Mode();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Manager implements UTDRoomManager {
  final frames = _Counted<UTDDataFrame>();
  int get listens => frames.listens;

  @override
  Stream<UTDDataFrame> get dataFrameStream => frames.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Counts every `listen` call (a broadcast controller's onListen fires only for the first listener).
class _CountingStream<T> extends Stream<T> {
  _CountingStream(this._inner, this._onListen);
  final Stream<T> _inner;
  final void Function() _onListen;

  @override
  bool get isBroadcast => true;

  @override
  StreamSubscription<T> listen(void Function(T event)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    _onListen();
    return _inner.listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }
}

class _Counted<T> {
  int listens = 0;
  final c = StreamController<T>.broadcast();
  late final Stream<T> stream = _CountingStream<T>(c.stream, () => listens++);
  bool get hasListener => c.hasListener;
}

class _Controller implements UTDRoomController {
  final manager = _Manager();
  late final data = _Counted<Map<String, dynamic>>();
  final joined = StreamController<Participant>.broadcast();
  final left = StreamController<Participant>.broadcast();
  final seats = _Seats();

  @override
  UTDRoomManager get roomManager => manager;
  @override
  Stream<Map<String, dynamic>> get dataStream => data.stream;
  @override
  Stream<Participant> get participantJoinedStream => joined.stream;
  @override
  Stream<Participant> get participantLeftStream => left.stream;
  @override
  UTDSeatController get seatController => seats;
  @override
  Future<bool> Function(Map<String, dynamic> data)? onInvitationUI;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final room = RoomData.instance;

  void start() => room.initRtm(
        roomId: '1',
        userModelId: '2',
        isHost: false,
        tickerProvider: const TestVSync(),
      );

  setUp(() {
    room.disposeRtm();
    room.utdController = null;
  });

  tearDown(() {
    room.disposeRtm();
    room.utdController = null;
  });

  test('initRtm before the kit hands over its controller subscribes the moment it arrives', () {
    start();
    final c = _Controller();
    expect(c.manager.frames.hasListener, isFalse);

    room.utdController = c;

    expect(c.manager.frames.hasListener, isTrue, reason: 'gift frames must reach the handler');
    expect(c.data.hasListener, isTrue);
    expect(c.joined.hasListener, isTrue);
    expect(c.left.hasListener, isTrue);
    expect(c.onInvitationUI, isNotNull);
    expect(c.seats.modeId.listened, isTrue);
  });

  test('a second initRtm while still waiting does not stack a second wait', () {
    start();
    start();
    final c = _Controller();
    room.utdController = c;
    expect(c.manager.listens, 1);
    expect(c.data.listens, 1);
    // A later controller swap must not subscribe again (the wait was one-shot).
    final c2 = _Controller();
    room.utdController = c2;
    expect(c2.manager.frames.hasListener, isFalse);
  });

  test('a controller already there from the start is subscribed once (minimize restore)', () {
    final c = _Controller();
    room.utdController = c;
    start();
    start();
    expect(c.manager.listens, 1);
    expect(c.data.listens, 1);
  });

  test('disposeRtm while waiting cancels the wait', () {
    start();
    room.disposeRtm();
    final c = _Controller();
    room.utdController = c;
    expect(c.manager.frames.hasListener, isFalse);
  });
}
