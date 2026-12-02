import 'dart:io';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/data/model/my_rooms_model.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/home_looks.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me/me_empty_box.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me/me_hero_card.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me/me_switch.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me/rooms_me_look.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/me_view_body.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

/// The "me" tab of the rooms home as the design of 2026-11-13 draws it: the hero card of my room, the segmented switch, the section title and the
/// rows (the most listened first), and a small dotted empty box under the switch.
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

/// The real use case type, answering with an empty page (what the server says when nobody has a room open).
class _NoRooms implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => Future.value(Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(const BaseResponse<List<RoomModel>>(success: true, message: '', data: <RoomModel>[])));
}

class _HomeBloc extends HomeBloc {
  _HomeBloc() : super(_NoRooms());

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(HomeState s) => emit(s);
}

MyRoom _mine({int visitors = 0}) => MyRoom.fromJson({'id': 7, 'name': 'Tabtab', 'visitors_count': visitors, 'visitors_images': ['a', 'b', 'c', 'd']});

RoomEntity _room(String name, int listeners) => RoomEntity(id: listeners, name: name, visitorsCount: listeners, ownerName: 'Dina', cover: '', ownerImage: '');

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('me_tab_hive').path));

  setUp(() {
    MyDataModel.fromJson(const {'id': 42});
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedUser());
    Look.reset();
    lookRegistry.clear();
  });

  tearDown(() async {
    MyDataModel.getInstance().clearInstance();
    Look.reset();
    lookRegistry.clear();
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(375 * 2, 812 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: Scaffold(body: child))));
    await tester.pump();
  }

  group('the hero card', () {
    testWidgets('a room with people in it says live, and its button enters it', (tester) async {
      var entered = 0;
      await pump(tester, MeHeroCard(room: _mine(visitors: 12), onEnter: () => entered++));
      expect(tester.getSize(find.byKey(const ValueKey('me_hero_card'))).height, 188.h);
      expect(find.text(RoomStrings.liveNow), findsOneWidget);
      expect(find.text(RoomStrings.myRoomBadge), findsOneWidget);
      expect(find.text(RoomStrings.enterTheRoom), findsOneWidget);
      expect(find.text('Tabtab'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('me_hero_enter')));
      expect(entered, 1);
    });

    testWidgets('an empty room is opened, not entered, and is not marked live', (tester) async {
      await pump(tester, MeHeroCard(room: _mine(), onEnter: () {}));
      expect(find.text(RoomStrings.liveNow), findsNothing);
      expect(find.text(RoomStrings.myRoomBadge), findsOneWidget);
      expect(find.text(RoomStrings.openTheRoom), findsOneWidget);
      expect(find.text(RoomStrings.enterTheRoom), findsNothing);
    });

    testWidgets('no room: the card names it and one button creates it', (tester) async {
      var created = 0;
      await pump(tester, MeNoRoomCard(onCreate: () => created++));
      expect(find.text(RoomStrings.noRoomYet), findsOneWidget);
      await tester.tap(find.text(RoomStrings.createMyRoom));
      expect(created, 1);
    });
  });

  group('the switch', () {
    testWidgets('is 44 high, draws a number only for a list that has rooms, and moves the controller', (tester) async {
      late TabController controller;
      await pump(
        tester,
        _WithController(
          onController: (c) => controller = c,
          builder: (c) => MeSwitch(controller: c, labels: const ['A', 'B', 'C'], liveCounts: const [3, 0, null]),
        ),
      );
      expect(tester.getSize(find.byKey(const ValueKey('me_switch'))).height, 44.h);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      await tester.tap(find.text('C'));
      await tester.pumpAndSettle();
      expect(controller.index, 2);
    });
  });

  group('the tab', () {
    Future<_HomeBloc> open(WidgetTester tester, {List<RoomEntity> follow = const [], void Function(String)? goToTab}) async {
      final bloc = _HomeBloc();
      if (follow.isNotEmpty) bloc.put(bloc.state.copyWith(reqStateFollow: RequestState.loaded, follow: follow));
      await pump(tester, MeViewBody(bloc: bloc, goToTab: goToTab));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 400));
      return bloc;
    }

    testWidgets('lists the rooms with the most listeners first, under the title of the list', (tester) async {
      await open(tester, follow: [_room('small', 3), _room('big', 40), _room('middle', 9)]);
      expect(find.text(RoomStrings.followingRoomsNow), findsOneWidget);
      // the lists answer with each room's owner, not with who is inside: the line names the owner as that and never says a friend is in the room
      expect(find.text(RoomStrings.roomOwnerLine.replaceAll('{name}', 'Dina')), findsNWidgets(3));
      expect(find.textContaining('in the room'), findsNothing);
      // the listeners dot comes first (at the start), then the number
      final dot = tester.getTopLeft(find.byKey(const ValueKey('me_row_dot')).first).dx;
      final number = tester.getTopLeft(find.text(RoomStrings.listenersCount.replaceAll('{count}', '40'))).dx;
      expect(dot < number, isTrue, reason: 'dot $dot, number $number');
      expect(find.text(RoomStrings.enterShort), findsNWidgets(3), reason: 'each row has its own enter button');
      expect(find.text(RoomStrings.listenersCount.replaceAll('{count}', '40')), findsOneWidget);
      final y = {for (final n in ['small', 'big', 'middle']) n: tester.getTopLeft(find.text(n)).dy};
      expect(y['big']! < y['middle']! && y['middle']! < y['small']!, isTrue, reason: '$y');
    });

    testWidgets('the switch draws the count of a list that was opened and nothing on the lists nobody asked for', (tester) async {
      await open(tester, follow: [_room('a', 1), _room('b', 2), _room('c', 3)]);
      final badge = find.descendant(of: find.byKey(const ValueKey('me_switch_1')), matching: find.text('3'));
      expect(badge, findsOneWidget, reason: 'the following list has 3 rooms');
      expect(find.descendant(of: find.byKey(const ValueKey('me_switch')), matching: find.text('0')), findsNothing);
      for (final i in [0, 2]) {
        expect(find.descendant(of: find.byKey(ValueKey('me_switch_$i')), matching: find.byType(Container)), findsNWidgets(1), reason: 'segment $i: only its own box, no count circle');
      }
    });

    testWidgets('an empty list is a small dotted box under the switch, and its button opens the popular rooms', (tester) async {
      final went = <String>[];
      await open(tester, goToTab: went.add);
      final box = tester.getRect(find.byKey(const ValueKey('me_empty_box')));
      final switchBox = tester.getRect(find.byKey(const ValueKey('me_switch')));
      expect(find.byType(MeEmptyBox), findsOneWidget);
      expect(box.top - switchBox.bottom, lessThan(40.h), reason: 'it sits right under the switch');
      expect(box.height, lessThan(300.h), reason: 'it is not a full screen');
      await tester.tap(find.byKey(const ValueKey('me_empty_explore')));
      expect(went, ['popular']);
    });
  });

  group('the avatars of the hero card', () {
    Future<List<double>> lefts(WidgetTester tester, TextDirection dir) async {
      tester.view.physicalSize = const Size(375 * 2, 812 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(home: Directionality(textDirection: dir, child: const Scaffold(body: Center(child: MeAvatarStack(images: ['a', 'b', 'c']))))),
        ),
      );
      await tester.pump();
      return [for (var i = 0; i < 3; i++) tester.getTopLeft(find.byType(PositionedDirectional).at(i)).dx];
    }

    testWidgets('the first avatar sits at the start: leftmost in LTR, rightmost in RTL', (tester) async {
      final ltr = await lefts(tester, TextDirection.ltr);
      expect(ltr[0] < ltr[1] && ltr[1] < ltr[2], isTrue, reason: '$ltr');
      final rtl = await lefts(tester, TextDirection.rtl);
      expect(rtl[0] > rtl[1] && rtl[1] > rtl[2], isTrue, reason: '$rtl');
    });
  });

  group('the look', () {
    test('the default is the kit\'s numbers, and a registered one follows the home look chosen', () {
      expect(RoomsMeLook.current().heroRadius, 24);
      expect(RoomsMeLook.current().rowRadius, 16);
      lookRegistry.register(const LookRegistration<RoomsMeLook>(point: roomsMeLookPoint, look: 'mico', value: RoomsMeLook(rowRadius: 22)));
      expect(RoomsMeLook.current().rowRadius, 16, reason: 'no home look chosen');
      Look.apply({roomsHomePoint: 'mico'});
      expect(RoomsMeLook.current().rowRadius, 22);
      Look.apply({roomsHomePoint: 'chip_filters'});
      expect(RoomsMeLook.current().rowRadius, 16, reason: 'nothing registered for that one');
    });

    test('the four home looks each register the me tab look', () {
      registerRoomsMeLooks();
      expect(lookRegistry.all.where((e) => e.point == roomsMeLookPoint).map((e) => e.look).toSet(), {'sticky_tabs', 'header_tabs', 'chip_filters', 'mico'});
    });
  });
}

class _WithController extends StatefulWidget {
  const _WithController({required this.builder, required this.onController});

  final Widget Function(TabController) builder;
  final void Function(TabController) onController;

  @override
  State<_WithController> createState() => _WithControllerState();
}

class _WithControllerState extends State<_WithController> with SingleTickerProviderStateMixin {
  late final TabController c = TabController(length: 3, vsync: this)..let(widget.onController);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(c);
}

extension on TabController {
  void let(void Function(TabController) f) => f(this);
}
