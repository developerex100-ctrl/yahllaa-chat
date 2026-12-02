import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/music/music_module.dart';
import 'package:general/src/features/music/music_room_places.dart';
import 'package:general/src/features/music/presentation/bloc/music_room_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/manager/room_cleanup_helper.dart';
import 'package:general/src/features/room/presentation/room_controller.dart' show RoomData;

/// App wave5e #326: the room ends the features' sessions (the lucky-gift end,
/// the music player) through the session hooks and no longer names them.
class _FakePlayer implements AudioPlayer {
  bool stopped = false;

  @override
  Future<void> stop() async => stopped = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _SpyMusic extends MusicRoomBloc {
  final List<Object> seen = [];

  void usePlayer(AudioPlayer player) => emit(state.copyWith(audioPlayer: player));

  @override
  void onEvent(MusicRoomEvent event) {
    // The destroy event is only recorded: its own handling may also stop the
    // player, and what is under test is the direct stop that does not wait for it.
    seen.add(event);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // the music bloc builds a real AudioPlayer; its platform channels answer nothing
  for (final channel in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(channel), (call) async => null);
  }
  setUp(roomSessionListeners.clear);
  tearDown(roomSessionListeners.clear);

  group('the hooks runners', () {
    test('endSession hooks run in order, each waited for', () async {
      final log = <String>[];
      roomSessionListeners
        ..register(RoomSessionListener(id: 'a', order: 1, endSession: () async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          log.add('a');
        }))
        ..register(RoomSessionListener(id: 'b', order: 2, endSession: () => log.add('b')));

      await runRoomSessionEnds();

      expect(log, ['a', 'b']);
    });

    test('a hook that throws does not stop the others, and none at all is fine', () async {
      await runRoomSessionEnds();
      await runRoomLeaveForGood();

      var left = 0;
      roomSessionListeners
        ..register(RoomSessionListener(id: 'bad', order: 1, onLeaveForGood: () => throw StateError('x')))
        ..register(RoomSessionListener(id: 'ok', order: 2, onLeaveForGood: () => left++));
      final errors = <Object>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.exception);
      addTearDown(() => FlutterError.onError = previous);

      await runRoomLeaveForGood();

      expect(left, 1);
      expect(errors, hasLength(1));
    });
  });

  group('who provides the hooks', () {
    test('the lucky-gift add-on ends its lucky-gift session through endSession', () {
      expect(roomLuckySession.data['endSession'], isNotNull);
    });

    test('the music module registers its session: leave-for-good stops the player, cleanup resets the bloc', () {
      MusicModule().registerRoomPlaces();
      final music = roomSessionListeners.all.singleWhere((l) => l.id == 'music');
      expect(music.onLeaveForGood, isNotNull);
      expect(music.cleanup, isNotNull);
      expect(identical(music, musicRoomSession), isTrue);
    });
  });

  group('the music hooks (with a fake player)', () {
    final di = GetIt.instance;

    Future<void> without() async {
      if (di.isRegistered<MusicRoomBloc>()) await di.unregister<MusicRoomBloc>();
    }

    setUp(without);
    tearDown(without);

    test('leaving for good tells the bloc to destroy its list and stops the player', () async {
      final bloc = _SpyMusic();
      final player = _FakePlayer();
      bloc.usePlayer(player);
      di.registerSingleton<MusicRoomBloc>(bloc);

      final leaving = leaveMusicRoom();
      // stopped at once, before the destroy event is handled (the guarantee the
      // old cleanup gave: no orphaned player after entering the next room)
      expect(player.stopped, isTrue);
      await leaving;

      expect(bloc.seen.whereType<DestroyMusicRoomListEvent>(), hasLength(1));
    });

    test('the room teardown gives the music bloc a fresh instance next time', () {
      var built = 0;
      di.registerLazySingleton<MusicRoomBloc>(() {
        built++;
        return MusicRoomBloc();
      });
      final first = di<MusicRoomBloc>();
      expect(di<MusicRoomBloc>(), same(first));

      resetMusicRoom();
      final second = di<MusicRoomBloc>();

      expect(second, isNot(same(first)));
      expect(built, 2);
    });
  });

  test('the room cleanup no longer imports or names the gift and music features', () {
    final s = File('lib/src/features/room/presentation/manager/room_cleanup_helper.dart').readAsStringSync();
    expect(s.contains('features/gift/'), isFalse);
    expect(s.contains('features/music/'), isFalse);
    expect(s.contains('LuckyGiftService'), isFalse);
    expect(s.contains('MusicRoomBloc'), isFalse);
    expect(s.contains('runRoomSessionEnds()'), isTrue);
    expect(s.contains('runRoomLeaveForGood()'), isTrue);
  });

  group('the room cleanup drives the hooks', () {
    test('leaving waits for the session end; a room switch does not wait but still starts it', () async {
      final end = Completer<void>();
      var exited = 0;
      var started = 0;
      roomSessionListeners.register(RoomSessionListener(
        id: 'fake',
        onExit: () => exited++,
        endSession: () {
          started++;
          return end.future;
        },
      ));

      // switch path: returns while the end is still pending
      await RoomCleanupHelper().preCleanup(deferSessionEnd: true);
      expect((exited, started), (1, 1));
      expect(end.isCompleted, isFalse);

      // leaving path: only returns once the end is done
      var returned = false;
      final leaving = RoomCleanupHelper().preCleanup().then((_) => returned = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(returned, isFalse);
      end.complete();
      await leaving;
      expect(returned, isTrue);
      expect(started, 2);
    });

    test('leaving for good runs the hooks; with no feature hooks the cleanup still completes', () async {
      RoomData.instance.room = EnterRoomModel();
      await RoomCleanupHelper().preCleanup();
      await RoomCleanupHelper().cleanupAudio();

      var left = 0;
      roomSessionListeners.register(RoomSessionListener(id: 'fake', onLeaveForGood: () => left++));
      await RoomCleanupHelper().cleanupAudio();
      expect(left, 1);
    });
  });
}
