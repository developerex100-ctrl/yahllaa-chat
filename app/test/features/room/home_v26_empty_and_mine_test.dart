import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/ui/app_empty_state.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/countries_body.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:dartz/dartz.dart' show Right;
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/all_view_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me_view_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/rooms_empty_state.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_state.dart';
import 'package:general/src/features/room/presentation/my_rooms/my_room_card.dart';
import 'package:get_it/get_it.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _LoadedUser extends FetchUserDataBloc {
  _LoadedUser() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: MyDataModel.getInstance()));
  }
}

/// What the server answers for the rooms list: the real use case type, answering with whatever page the test hands it.
class _Rooms implements FetchRoomsUC {
  _Rooms([this.page]);

  final BaseResponse<List<RoomModel>>? page;

  @override
  dynamic noSuchMethod(Invocation i) => page == null ? Completer<Never>().future : Future.value(Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(page!));
}

class _MyRoomsUc implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _MyRoomsBloc extends FetchMyRoomDataBloc {
  _MyRoomsBloc() : super(fetchMyRoomDataUc: _MyRoomsUc());

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(FetchMyRoomDataState s) => emit(s);
}

class _HomeBloc extends HomeBloc {
  _HomeBloc([FetchRoomsUC? uc]) : super(uc ?? _Rooms());

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(HomeState s) => emit(s);
}

/// v26 (Dina's shots): the "mine" tab of the home was a plain grey screen and an empty popular list said nothing.
///  - The grey was the framework's error box of a release build: the user's own room card read `audioRoom!` while the user's rooms had not
///    loaded (or the answer had no audio room) and threw, so the whole tab stayed grey for as long as that was so.
///  - The popular list drew nothing when the server returned no rooms.
void main() {
  setUp(() {
    MyDataModel.fromJson(const {'id': 42});
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedUser());
  });

  tearDown(() async {
    MyDataModel.getInstance().clearInstance();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  Widget host(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
      );

  group('the user\'s own room card on the mine tab', () {
    for (final entry in {
      'before the user\'s rooms were asked for': const FetchMyRoomDataState(),
      'while they load': const FetchMyRoomDataState(requestState: RequestState.loading),
      'when the answer failed': const FetchMyRoomDataState(requestState: RequestState.error),
      'when the answer carried no audio room': const FetchMyRoomDataState(requestState: RequestState.loaded),
    }.entries) {
      testWidgets('throws nothing ${entry.key}', (tester) async {
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final bloc = _MyRoomsBloc();
        GetIt.instance.registerSingleton<FetchMyRoomDataBloc>(bloc);
        await tester.pumpWidget(host(const MyRoomCard()));
        bloc.put(entry.value);
        await tester.pump();

        // the untranslated English label of the create card may overflow in a test; anything else (the null check) must not happen
        final thrown = tester.takeException();
        expect(thrown == null || '$thrown'.contains('overflowed'), isTrue, reason: '$thrown');
        expect(find.byType(MyRoomCard), findsOneWidget);
      });
    }
  });

  group('the popular list', () {
    testWidgets('says there are no rooms when the request ended loaded with no room in it', (tester) async {
      final bloc = _HomeBloc();
      bloc.put(bloc.state.copyWith(reqStatePopular: RequestState.loaded, popular: const []));
      await tester.pumpWidget(host(AllViewBody(bloc: bloc)));
      await tester.pump();

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text(RoomStrings.noRoomsNow), findsOneWidget);
      expect(find.text(RoomStrings.noRoomsNowSub), findsOneWidget);
      expect(find.byKey(const ValueKey('quiet_disc')), findsOneWidget, reason: 'the microphone-in-a-house of the design');
      expect(tester.getSize(find.byKey(const ValueKey('quiet_disc'))).width, 108.w, reason: 'the disc is the 108 the design asks for');
    });

    testWidgets('the empty block sits right under the ranking, not in the middle or at the bottom of the empty space', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bloc = _HomeBloc(_Rooms(const BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[])));
      await tester.pumpWidget(host(AllViewBody(bloc: bloc)));
      bloc.add(const FetchPopularRoomsEvent(isPopularLoading: true));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();

      final disc = tester.getRect(find.byKey(const ValueKey('quiet_disc')));
      final list = tester.getRect(find.byType(CustomScrollView));
      // what the list draws above the block (the countries bar and its gaps) is a few tens of dp; the block follows it with the kit's section gap
      expect(disc.top - list.top, lessThan(list.height * 0.2), reason: 'block top ${disc.top} in a list ${list.top}..${list.bottom}');
      expect(list.bottom - disc.bottom, greaterThan(list.height * 0.5), reason: 'the space under the block is left empty, the block is not pushed down');

      // the kit's section gap sits between the countries bar (and the md gap under it) and the block; the bar is its own box (none here: no feature fills it)
      final bar = tester.getRect(find.byType(CountriesBody, skipOffstage: false));
      final block = tester.getRect(find.byType(RoomsEmptyState));
      expect(block.top - (bar.bottom + AppSpace.md.h), closeTo(AppSpace.section.h, 0.5), reason: 'AppSpace.section over the block');
    });

    testWidgets('says nothing while it is still loading', (tester) async {
      final bloc = _HomeBloc();
      bloc.put(bloc.state.copyWith(reqStatePopular: RequestState.loading, popular: const []));
      await tester.pumpWidget(host(AllViewBody(bloc: bloc)));
      await tester.pump();

      expect(find.byType(AppEmptyState), findsNothing);
    });
  });

  group('the popular list, with what the server really answers', () {
    // BaseResponse.fromJson of {"data": [], ...} and of {"data": null, ...}: the two shapes of "no rooms"
    final shapes = {
      'an empty page (data: [])': const BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[]),
      'an answer without data (data: null)': const BaseResponse<List<RoomModel>>(success: true, message: '', data: null),
    };

    for (final shape in shapes.entries) {
      testWidgets('shows the empty state after ${shape.key}', (tester) async {
        final bloc = _HomeBloc(_Rooms(shape.value));
        await tester.pumpWidget(host(AllViewBody(bloc: bloc)));
        bloc.add(const FetchPopularRoomsEvent(isPopularLoading: true));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();

        expect(find.byType(AppEmptyState), findsOneWidget, reason: 'the state is ${bloc.state.reqStatePopular}');
        expect(find.text(RoomStrings.noRoomsNow), findsOneWidget);
      });

      testWidgets('a country with no rooms ends in the states the list answers, after ${shape.key}', (tester) async {
        final bloc = _HomeBloc(_Rooms(shape.value));
        bloc.add(const FilterPopularRoomsEvent(countryId: 101, isLoading: true, isFirstPage: true));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));

        expect(bloc.state.reqStateFilter, anyOf(RequestState.empty, RequestState.loaded));
        expect(bloc.state.filteredRooms, isEmpty);
      });
    }

    testWidgets('an empty page ends in RequestState.empty, the state the list must answer', (tester) async {
      final bloc = _HomeBloc(_Rooms(shapes.values.first));
      bloc.add(const FetchPopularRoomsEvent(isPopularLoading: true));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));

      expect(bloc.state.reqStatePopular, RequestState.empty);
    });
  });

  group('the mine tab, empty: a title of its own for each list and no "try again later"', () {
    const emptyPage = BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[]);

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('what the follow list and the friends list say when they are empty', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bloc = _HomeBloc(_Rooms(emptyPage));
      await tester.pumpWidget(host(MeViewBody(bloc: bloc)));
      await settle(tester);

      // the list it opens on (following): the real bloc ran the real answer to RequestState.empty
      expect(bloc.state.reqStateFollow, RequestState.empty);
      expect(find.text(RoomStrings.noRoomsOfFollowing), findsOneWidget);
      expect(find.text(RoomStrings.noRoomsHereSub), findsOneWidget);
      expect(find.text(RoomStrings.noRoomsMsg), findsNothing, reason: '"try again later" reads as a failed load');
      expect(find.text(RoomStrings.noRooms), findsNothing);
      expect(find.byKey(const ValueKey('me_empty_box')), findsOneWidget, reason: 'the small dotted box of the design');

      await tester.tap(find.text(RoomStrings.friends));
      await settle(tester);
      expect(find.text(RoomStrings.noRoomsOfFriends), findsOneWidget);
      expect(find.text(RoomStrings.noRoomsMsg), findsNothing);

      // the third list shows the newest rooms of everybody: it is named for that, not for creating a room
      expect(find.text(RoomStrings.createRoom), findsNothing);
      await tester.tap(find.text(RoomStrings.newest));
      await settle(tester);
      expect(find.text(RoomStrings.noNewRooms), findsOneWidget);
    });
  });

  group('the banner strip carries its own side margin (no Padding of the room around it)', () {
    testWidgets('the popular list gives the strip the full width', (tester) async {
      Places.register(
        'banners.strip',
        PlaceEntry(id: 'probe', feature: 'banners', data: {
          'builder': (BuildContext context, Map<String, Object?> args) => const SizedBox(key: ValueKey('strip_probe'), height: 20),
        }),
      );
      final bloc = _HomeBloc();
      await tester.pumpWidget(host(AllViewBody(bloc: bloc)));
      await tester.pump();

      expect(tester.getSize(find.byKey(const ValueKey('strip_probe'))).width, tester.getSize(find.byType(CustomScrollView)).width);
      // the strip keeps its own 12 above itself: the page puts no space over it
      expect(tester.getTopLeft(find.byKey(const ValueKey('strip_probe'))).dy, tester.getTopLeft(find.byType(CustomScrollView)).dy);
    });

    test('the sticky home and the popular list put the strip straight in its sliver', () {
      for (final path in [
        'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
        'lib/src/features/room/presentation/home_rooms/view/all_view_body.dart',
      ]) {
        final flat = File(path).readAsStringSync().replaceAll(RegExp(r'\s+'), '');
        expect(flat.contains("SliverToBoxAdapter(child:PlaceView('banners.strip'"), isTrue, reason: '$path: the strip is the child of its sliver');
      }
    });
  });
}
