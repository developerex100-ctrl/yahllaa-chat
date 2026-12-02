import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/live_session.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_win_bloc/lucky_gift_win_bloc.dart';
import 'package:general/src/features/live/live_module.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';
import 'package:general/src/features/room/presentation/component/widgets/background_widget.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/gift/presentation/gift_session_place.dart';
import 'package:general/src/features/gift/presentation/gift_session.dart' show closeGiftSessionScreen;
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/room_module.dart';

Map<String, Object?> _outcome(String coins) => {
      'userCoins': coins,
      'receiversId': const <String>[],
      'giftPriceT': 0,
      'giftImage': '',
      'giftName': '',
      'commentMessage': '',
    };

void _tell(PlaceEntry listener, Map<String, Object?> o) =>
    listener.get<void Function(Map<String, Object?>)>('onSent')!(o);

/// The room no longer reaches into the gift feature for these three moments:
/// the screen closing, the lucky-send coin balance, and (via the base) the gift
/// sheet. Each is a hook the room runs and the gift/live features register.
void main() {
  setUp(() {
    if (!di.isRegistered<RoomStateManager>()) {
      di.registerSingleton<RoomStateManager>(RoomStateManager());
    }
    RoomData.instance.myCoins.value = '';
  });

  tearDown(() {
    RoomStateManager().stateNotifier.value = RoomStateType.none;
  });

  test('the room screen closing runs every feature onScreenClosed hook', () {
    var ran = 0;
    final probe = RoomSessionListener(
      id: 'probe_screen_closed',
      feature: 'test',
      onScreenClosed: () => ran++,
    );
    roomSessionListeners.register(probe);
    addTearDown(roomSessionListeners.clear);

    runRoomSessionListeners((hook) => hook.onScreenClosed?.call());

    expect(ran, 1);
  });

  test('the room hands the screen closing to the gift session', () {
    expect(roomGiftSession.data['onScreenClosed'], isNotNull);
    expect(giftSessionEntry.data['closeScreen'], same(closeGiftSessionScreen));
  });

  test('a lucky send while in an audio room updates the room coin balance', () {
    _tell(roomLuckySentListener, _outcome('777'));
    expect(RoomData.instance.myCoins.value, '777');
  });

  test('a lucky send while broadcasting leaves the audio room balance alone', () {
    RoomStateManager().stateNotifier.value = RoomStateType.videoActive;
    _tell(roomLuckySentListener, _outcome('777'));
    expect(RoomData.instance.myCoins.value, '');
  });

  test('the room screen dispose runs the onScreenClosed hooks', () {
    final src = File('lib/src/features/room/presentation/room_screen.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final dispose = src.substring(src.indexOf('void dispose() {'));
    final body = dispose.substring(0, dispose.indexOf('super.dispose();'));
    expect(body, contains('runRoomSessionListeners((hook) => hook.onScreenClosed?.call());'));
  });

  group('closing the room screen drops only what the screen showed', () {
    setUpAll(() {
      final g = GetIt.instance;
      if (!g.isRegistered<GiftBloc>()) g.registerLazySingleton(() => GiftBloc());
      if (!g.isRegistered<AlphaGiftManagerBloc>()) {
        g.registerLazySingleton(() => AlphaGiftManagerBloc());
      }
      if (!g.isRegistered<LuckyGiftWinBloc>()) {
        g.registerLazySingleton(() => LuckyGiftWinBloc());
      }
    });

    test('video hidden, queued gifts of the new room and self-heal kept', () async {
      final bloc = GetIt.instance<GiftBloc>();
      bloc.add(const SetVideoVisibilityEvent(isVisible: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isVisible, isTrue);
      GiftController().normalGiftsToShow.add({'id': 9});

      Places.register('gift.session', giftSessionEntry);
      roomGiftSession.get<void Function()>('onScreenClosed')!();
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.isVisible, isFalse);
      expect(GiftController().normalGiftsToShow, isNotEmpty,
          reason: 'a room switch builds the new screen before disposing the old one');
      GiftController().normalGiftsToShow.clear();
    });
  });

  group('the live room lucky-send listener', () {
    tearDown(LiveSessions.clear);

    test('does nothing when no broadcast is active', () {
      LiveSessions.provide(_FakeLive(false));
      LiveRoomData.instance.myCoins.value = '1';
      _tell(liveLuckySentListener, _outcome('500'));
      expect(LiveRoomData.instance.myCoins.value, '1');
    });

    test('keeps the broadcast coin balance while live', () {
      LiveSessions.provide(_FakeLive(true));
      LiveRoomData.instance.myCoins.value = '1';
      _tell(liveLuckySentListener, _outcome('500'));
      expect(LiveRoomData.instance.myCoins.value, '500');
    });
  });

  group('a confirmed room gift send', () {
    tearDown(Places.clear);

    test('a bag gift reloads the bag', () {
      final gifts = _BagSpy();
      gifts.fill();
      handleRoomGiftSent(const {'message': 'sent', 'wasBag': true});
      expect(gifts.refreshes, 1);
    });

    test('a coin gift leaves the bag alone', () {
      final gifts = _BagSpy();
      gifts.fill();
      handleRoomGiftSent(const {'message': 'sent', 'wasBag': false});
      expect(gifts.refreshes, 0);
    });
  });
}

class _FakeLive extends Fake implements LiveSession {
  _FakeLive(this._active);
  final bool _active;
  @override
  bool get isActive => _active;
}

class _BagSpy {
  int refreshes = 0;

  void fill() => Places.register(
      'gift.refresh_bag',
      PlaceEntry(id: 'gift', data: {
        'call': (Map<String, Object?> args) async {
          refreshes++;
          return <String, Object?>{};
        },
      }));
}
