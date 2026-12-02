import 'package:hive/hive.dart';
import 'package:general/src/features/music/music_action.dart';
import 'package:general/src/core/base/places.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/room_media_sync.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/music/music_module.dart';
import 'package:general/src/features/music/music_media_sync.dart';
import 'package:general/src/features/music/presentation/bloc/music_room_bloc.dart';
import 'package:general/src/features/music/presentation/bloc/music_room_event.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:utd_media_client/utd_media_client.dart' as kit;

class _SpyMusic extends MusicRoomBloc {
  final List<MusicRoomEvent> seen = [];

  @override
  void add(MusicRoomEvent event) {
    seen.add(event);
  }
}

class _FakeMedia implements RoomMediaSync {
  bool playing = false;
  int released = 0;
  int refreshed = 0;
  int volumeApplied = 0;
  int payloadBuilt = 0;

  @override
  bool get isPlaying => playing;

  @override
  Map<String, dynamic>? buildSyncPayload() {
    payloadBuilt++;
    return {'sub_action': 'play'};
  }

  @override
  Future<void> applyCachedVolume() async => volumeApplied++;

  @override
  void releaseController() => released++;

  @override
  void refreshNowPlaying() => refreshed++;
}

class _Participant implements kit.Participant {
  _Participant(this._identity);
  final String _identity;

  @override
  String get identity => _identity;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

String _src(String path) => File(path).readAsStringSync();

/// App wave5e #330: the room reaches the shared player through the base
/// RoomMediaSync port and the music's own wire handlers, and no longer names it.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  TestWidgetsFlutterBinding.ensureInitialized();
  // the music bloc builds a real AudioPlayer; its platform channels answer nothing
  for (final channel in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(channel), (call) async => null);
  }

  final di = GetIt.instance;
  late _SpyMusic bloc;

  Future<void> freshBloc() async {
    if (di.isRegistered<MusicRoomBloc>()) await di.unregister<MusicRoomBloc>();
    bloc = _SpyMusic();
    di.registerSingleton<MusicRoomBloc>(bloc);
  }

  setUp(() async {
    roomWireHandlers.clear();
    RoomMediaSyncs.clear();
    RoomData.instance.musicControllerUserId = null;
    await freshBloc();
  });

  tearDown(() async {
    roomWireHandlers.clear();
    RoomMediaSyncs.clear();
    if (di.isRegistered<MusicRoomBloc>()) await di.unregister<MusicRoomBloc>();
  });

  group('the music provides the port and the wire handlers', () {
    test('registering the module gives the room its media sync and the three wire types', () {
      expect(RoomMediaSyncs.available, isFalse);
      MusicModule().registerDependencies(GetIt.asNewInstance());

      expect(RoomMediaSyncs.available, isTrue);
      expect(Places.entries('room.media'), hasLength(1));
      final ids = roomWireHandlers.all.map((h) => h.id).toSet();
      expect(ids, containsAll(['musicSync', 'playMusicForOneUser', 'destroyMusic']));
    });

    test('a remote DJ action is applied to the local player, as a play for a late-joiner sync', () {
      MusicModule().registerDependencies(GetIt.asNewInstance());
      MyDataModel.fromJson(const {'id': 100});

      dispatchRoomWire(RoomMessage(type: 'musicSync', data: {
        'controller_id': '7',
        'sub_action': MusicAction.pause.toString(),
        'song_url': 'u.mp3',
        'song_name': 'Song',
        'volume': 30,
        'position': 1500,
      }));
      final applied = bloc.seen.whereType<ApplyRemoteMusicEvent>().single;
      expect(applied.action, MusicAction.pause);
      expect((applied.songUrl, applied.songName, applied.volume, applied.positionMs, applied.controllerId),
          ('u.mp3', 'Song', 30.0, 1500, '7'));

      bloc.seen.clear();
      dispatchRoomWire(RoomMessage(type: 'playMusicForOneUser', data: {
        'controller_id': '7',
        'sub_action': MusicAction.pause.toString(),
      }));
      expect(bloc.seen.whereType<ApplyRemoteMusicEvent>().single.action, MusicAction.play);
    });

    test('our own echo is ignored and a destroyMusic stops the player through the receiver path', () {
      MusicModule().registerDependencies(GetIt.asNewInstance());
      MyDataModel.fromJson(const {'id': 100});

      dispatchRoomWire(RoomMessage(type: 'musicSync', data: {'controller_id': '100', 'sub_action': 'x'}));
      expect(bloc.seen, isEmpty);

      dispatchRoomWire(const RoomMessage(type: 'destroyMusic', data: {}));
      expect(bloc.seen.whereType<ApplyRemoteMusicEvent>().single.action, MusicAction.kill);
    });

    test('without the music nobody handles those messages and nothing throws', () {
      expect(dispatchRoomWire(const RoomMessage(type: 'musicSync', data: {'controller_id': '7'})), isFalse);
      expect(bloc.seen, isEmpty);
    });
  });

  group('the port implementation', () {
    test('refreshNowPlaying re-announces the current index', () {
      const MusicMediaSync().refreshNowPlaying();
      expect(bloc.seen.whereType<SetIndexSongPlayingRoomEvent>().single.index, bloc.state.nowPlaying);
    });

    test('applyCachedVolume restores the saved volume unless a song is playing', () async {
      SharedPreferences.setMockInitialValues({'music_volume': 35.0});
      await const MusicMediaSync().applyCachedVolume();
      expect(bloc.seen.whereType<SetVolumeRoomEvent>().single.volume, 35.0);
    });

    test('releaseController stops the player; with the bloc gone it only frees the lock', () async {
      RoomData.instance.musicControllerUserId = '7';
      const MusicMediaSync().releaseController();
      expect(bloc.seen.whereType<ApplyRemoteMusicEvent>().single.action, MusicAction.kill);

      await bloc.close();
      RoomData.instance.musicControllerUserId = '7';
      const MusicMediaSync().releaseController();
      expect(RoomData.instance.musicControllerUserId, isNull);
    });
  });

  group('the room consumers (with a fake port)', () {
    test('a DJ leaving is released through the port; with no player the lock is just freed', () {
      RoomData.instance.musicControllerUserId = '7';
      final media = _FakeMedia();
      RoomMediaSyncs.provide(media);

      onUserLeft(_Participant('7'));
      expect(media.released, 1);

      onUserLeft(_Participant('8')); // someone else: untouched
      expect(media.released, 1);

      RoomMediaSyncs.clear();
      RoomData.instance.musicControllerUserId = '7';
      onUserLeft(_Participant('7'));
      expect(RoomData.instance.musicControllerUserId, isNull);
    });

    test('the active DJ builds the late joiner sync from the port, once playing', () async {
      MyDataModel.fromJson(const {'id': 100});
      RoomData.instance.room = EnterRoomModel(ownerId: 5);
      RoomData.instance.musicControllerUserId = '100';
      final media = _FakeMedia()..playing = true;
      RoomMediaSyncs.provide(media);

      await runZonedGuarded(() async {
        onUserJoined(_Participant('9'));
        await Future<void>.delayed(const Duration(seconds: 3));
      }, (_, __) {}); // the send itself needs a live room

      expect(media.payloadBuilt, 1);

      // a viewer who is not the DJ never builds one
      RoomData.instance.musicControllerUserId = '7';
      media.payloadBuilt = 0;
      await runZonedGuarded(() async {
        onUserJoined(_Participant('9'));
        await Future<void>.delayed(const Duration(seconds: 3));
      }, (_, __) {});
      expect(media.payloadBuilt, 0);
    });
  });

  test('the room files no longer name the music', () {
    for (final f in [
      'lib/src/features/room/presentation/room_controller.dart',
      'lib/src/features/room/presentation/room_screen.dart',
      'lib/src/features/room_cinema/presentation/media_message_handler.dart',
    ]) {
      expect(_src(f).contains('features/music/'), isFalse, reason: f);
      expect(_src(f).contains('MusicRoomBloc'), isFalse, reason: f);
    }
    final processor = _src('lib/src/features/room/engine/room_message_processor.dart');
    for (final type in ['musicSync', 'playMusicForOneUser', 'destroyMusic']) {
      expect(processor.contains('"$type"'), isFalse, reason: '$type is the music\'s wire message now');
    }
    expect(_src('lib/src/features/room/presentation/room_screen.dart').contains('RoomMediaSyncs.current.refreshNowPlaying()'), isTrue);
  });
}
