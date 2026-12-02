// "My rooms" belongs to the rooms feature: live reads it through MyRoomsPort,
// and a build without the rooms feature has nobody providing it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/my_rooms_port.dart';
import 'package:general/src/features/room/data/model/my_rooms_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/room/room_slots.dart';
import 'package:general/src/core/index.dart' show RequestState, di, navKey;
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/presentation/home_actions/my_rooms_home_hook.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_event.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_state.dart';
import 'package:general/src/features/room/presentation/my_rooms/my_room_card.dart';
import 'package:get_it/get_it.dart';

class _Bloc extends Bloc<BaseFetchMyRoomDataEvent, FetchMyRoomDataState>
    implements FetchMyRoomDataBloc {
  _Bloc() : super(const FetchMyRoomDataState()) {
    on<FetchMyRoomDataEvent>((_, __) => fetches++);
  }
  int fetches = 0;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _UserBloc extends Bloc<BaseGetMyDataEvent, FetchUserDataState>
    implements FetchUserDataBloc {
  _UserBloc() : super(const FetchUserDataState());
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  tearDown(MyRoomsPort.clear);

  test('nothing provided: no rooms', () {
    expect(MyRoomsPort.rooms, isNull);
  });

  test('provided reader is followed live, and clear removes it', () {
    MyRoomsModel? current;
    MyRoomsPort.provide(() => current);
    expect(MyRoomsPort.rooms, isNull);
    current = const MyRoomsModel();
    expect(MyRoomsPort.rooms, same(current));
    MyRoomsPort.clear();
    expect(MyRoomsPort.rooms, isNull);
  });

  testWidgets('enterOwned is a no-op without the rooms feature and follows the provided flow',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));
    await MyRoomsPort.enterOwned(ctx, null);

    var calls = 0;
    MyRoomsPort.provideEntry((_, room) async => calls++);
    await MyRoomsPort.enterOwned(ctx, null);
    expect(calls, 1);
    MyRoomsPort.clear();
    await MyRoomsPort.enterOwned(ctx, null);
    expect(calls, 1);
  });

  group('home hook and header card (the rooms feature fills them)', () {
    late _Bloc rooms;

    setUp(() {
      rooms = _Bloc();
      GetIt.instance.registerSingleton<FetchMyRoomDataBloc>(rooms);
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_UserBloc());
      homeShownHooks.clear();
      homeRoomsHeaderCards.clear();
    });
    tearDown(() async {
      homeShownHooks.clear();
      homeRoomsHeaderCards.clear();
      AppFeatures.reset();
      await GetIt.instance.reset();
    });

    test('hook loads my rooms once, and not again once they are loaded', () async {
      myRoomsHomeHook.run(_FakeContext());
      await Future<void>.delayed(Duration.zero);
      expect(rooms.fetches, 1);

      // ignore: invalid_use_of_visible_for_testing_member
      rooms.emit(rooms.state.copyWith(requestState: RequestState.loaded));
      myRoomsHomeHook.run(_FakeContext());
      await Future<void>.delayed(Duration.zero);
      expect(rooms.fetches, 1);
    });

    test('card refresh re-fetches (pull to refresh)', () async {
      myRoomCardSlot.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(rooms.fetches, 1);
    });

    test('both follow the voice_rooms switch', () {
      homeShownHooks.register(myRoomsHomeHook);
      homeRoomsHeaderCards.register(myRoomCardSlot);
      expect(homeShownHooks.visible(), contains(myRoomsHomeHook));
      expect(homeRoomsHeaderCards.visible(), contains(myRoomCardSlot));

      AppFeatures.applyFromJson({
        'voice_rooms': {'enabled': false},
      });
      expect(homeShownHooks.visible(), isEmpty);
      expect(homeRoomsHeaderCards.visible(), isEmpty);
    });

    test('card sits on top of the other header cards', () {
      final other = HomeRoomsHeaderCard(
          id: 'other', order: 20, builder: (_) => const SizedBox(), refresh: () {});
      homeRoomsHeaderCards
        ..register(other)
        ..register(myRoomCardSlot);
      expect(homeRoomsHeaderCards.visible().first, same(myRoomCardSlot));
    });

    testWidgets('card builds, asks for the rooms, and stays empty until the user is loaded',
        (tester) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          navigatorKey: navKey,
          home: Scaffold(
              body: Builder(builder: (c) => myRoomCardSlot.builder(c))),
        ),
      ));
      await tester.pump();
      expect(find.byType(MyRoomCard), findsOneWidget);
      expect(rooms.fetches, 1);
      expect(find.byType(SizedBox), findsWidgets);
      expect(di<FetchMyRoomDataBloc>(), same(rooms));
    });
  });
}

class _FakeContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
