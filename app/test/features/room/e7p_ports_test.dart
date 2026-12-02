import '../gift/support/strip_queue.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_media_sync.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/engine/room_seat_map.dart';
import 'package:general/src/core/base/places.dart';

class _Media implements RoomMediaSync {
  int applied = 0;
  @override
  bool get isPlaying => true;
  @override
  Map<String, dynamic>? buildSyncPayload() => {'t': 1};
  @override
  Future<void> applyCachedVolume() async => applied++;
  @override
  void releaseController() {}
  @override
  void refreshNowPlaying() {}
}

void main() {
  tearDown(() {
    roomSessionListeners.clear();
    StripQueue.clear();
    Places.clear();
    RoomMediaSyncs.clear();
    RoomSeatMaps.clear();
  });

  group('async room cleanup', () {
    test('waits for each cleanup, in order, one after the other', () async {
      final log = <String>[];
      roomSessionListeners
        ..register(RoomSessionListener(
            id: 'a',
            order: 1,
            cleanup: () async {
              log.add('a start');
              await Future<void>.delayed(const Duration(milliseconds: 20));
              log.add('a end');
            }))
        ..register(RoomSessionListener(
            id: 'b', order: 2, cleanup: () => log.add('b')));
      await runRoomSessionCleanups();
      expect(log, ['a start', 'a end', 'b']);
    });

    test('a cleanup that throws does not stop the others', () async {
      var ran = false;
      roomSessionListeners
        ..register(RoomSessionListener(
            id: 'a', order: 1, cleanup: () async => throw StateError('x')))
        ..register(RoomSessionListener(
            id: 'b', order: 2, cleanup: () => ran = true));
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);
      await runRoomSessionCleanups();
      expect(ran, isTrue);
      expect(errors, hasLength(1));
    });

    test('a listener without a cleanup does not stop the rest', () async {
      var ran = false;
      roomSessionListeners
        ..register(const RoomSessionListener(id: 'a', order: 1))
        ..register(RoomSessionListener(
            id: 'b', order: 2, cleanup: () => ran = true));
      await runRoomSessionCleanups();
      expect(ran, isTrue);
    });

    test('a sync cleanup assigned the old way still works', () async {
      var n = 0;
      roomSessionListeners
          .register(RoomSessionListener(id: 'a', cleanup: () => n++));
      await runRoomSessionCleanups();
      expect(n, 1);
    });
  });

  test('RoomSeatMap none has no host or visitors keys', () {
    expect(RoomSeatMaps.current.hostAvatarKey, isNull);
    expect(RoomSeatMaps.current.visitorsBarKey, isNull);
  });

  test('without the gift feature the refresh_bag action has nobody to answer', () async {
    Places.clear();
    expect(await Places.call('gift.refresh_bag', const {}), isNull);
  });

  group('AnnouncementQueue', () {
    test('without a provider both calls are no-ops', () {
      expect(StripQueue.available, isFalse);
      StripQueue.enqueue({'a': 1}, 'k');
      StripQueue.dismissCurrent();
    });
    test('provider gets enqueue and dismiss; clear removes them', () {
      final log = <String>[];
      StripQueue.provide(
          enqueue: (b, k) => log.add('$k ${b['a']}'),
          dismissCurrent: () => log.add('dismiss'));
      expect(StripQueue.available, isTrue);
      StripQueue.enqueue({'a': 1}, 'k');
      StripQueue.dismissCurrent();
      expect(log, ['k 1', 'dismiss']);
      StripQueue.clear();
      StripQueue.dismissCurrent();
      expect(log, hasLength(2));
      expect(StripQueue.available, isFalse);
    });
  });


  group('RoomSceneContext.extras', () {
    test('empty by default, carries what the room puts', () {
      const a = RoomSceneContext(roomId: '1', ownerId: '2', isHost: false);
      expect(a.extras, isEmpty);
      const b = RoomSceneContext(
          roomId: '1', ownerId: '2', isHost: false, extras: {'p': 3});
      expect(b.extras['p'], 3);
    });
  });
}
