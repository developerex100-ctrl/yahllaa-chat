import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show RequestState, MyDataModel;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_row.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The signed-in user's data, loaded: the guard of every home list before it enters a room.
class _LoadedBloc extends FetchUserDataBloc {
  _LoadedBloc() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: MyDataModel.getInstance()));
  }
}

const _egypt = CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG');

RoomEntity _room({String streamType = 'audio', CountryRoomEntity? country = _egypt}) => RoomEntity(
      id: 7,
      roomId: 'r-7',
      name: 'Room 7',
      visitorsCount: 21,
      cover: '',
      ownerId: 99,
      country: country,
      streamType: streamType,
    );

Future<void> _pump(WidgetTester tester, RoomEntity room, {VoidCallback? onTap}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(home: Scaffold(body: MicoRoomRow(key: const ValueKey('row'), roomEntity: room, onTap: onTap))),
  ));
  await tester.pump();
}

void main() {
  late List<Map<String, Object?>> entered;
  late List<Map<String, Object?>> flags;
  late Directory tmp;

  // the cover goes through the image cache, which opens a Hive box
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_mico_row');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    entered = [];
    flags = [];
    Places.register(
      'room.enter',
      PlaceEntry(id: 'test', feature: 'voice_rooms', data: {
        'call': (Map<String, Object?> args) async {
          entered.add(args);
          return <String, Object?>{};
        },
      }),
    );
    Places.register(
      'user.flag',
      PlaceEntry(id: 'test', feature: 'voice_rooms', data: {
        'builder': (BuildContext context, Map<String, Object?> args) {
          flags.add(args);
          return const SizedBox(key: ValueKey('flag'), width: 18, height: 14);
        },
      }),
    );
  });

  tearDown(() async {
    Places.clear();
    await GetIt.instance.reset();
  });

  group('the tap', () {
    testWidgets('an audio room with the user loaded is entered through the room.enter place, as the other lists enter it', (tester) async {
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedBloc());
      final room = _room();
      await _pump(tester, room);
      await tester.tap(find.byKey(const ValueKey('row')));
      await tester.pump();
      expect(entered.length, 1);
      expect(entered.single['room'], room);
      expect(entered.single['isLive'], false);
    });

    testWidgets('a live stream is not entered (the tap is ignored, as on the cards)', (tester) async {
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedBloc());
      await _pump(tester, _room(streamType: 'live'));
      await tester.tap(find.byKey(const ValueKey('row')));
      await tester.pump();
      expect(entered, isEmpty);
    });

    testWidgets('the user data not loaded yet: the room is not entered', (tester) async {
      GetIt.instance.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_A(), _B()));
      await _pump(tester, _room());
      await tester.tap(find.byKey(const ValueKey('row')));
      await tester.pump();
      expect(entered, isEmpty);
    });

    testWidgets('a list that hands its own tap gets that one and not the room', (tester) async {
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedBloc());
      var own = 0;
      await _pump(tester, _room(), onTap: () => own++);
      await tester.tap(find.byKey(const ValueKey('row')));
      await tester.pump();
      expect(own, 1);
      expect(entered, isEmpty);
    });
  });

  group('the country flag', () {
    testWidgets('is drawn beside the name from the room country, 18 by 14', (tester) async {
      await _pump(tester, _room());
      expect(find.byKey(const ValueKey('flag')), findsOneWidget);
      expect(flags.single['iso'], 'EG');
      expect(flags.single['countryId'], 64);
      expect(flags.single['ownerId'], 99);
      expect(flags.single['width'], 18.0);
      expect(flags.single['height'], 14.0);
      final flag = tester.getRect(find.byKey(const ValueKey('flag')));
      final name = tester.getRect(find.byKey(const ValueKey('mico_row_name')));
      expect(flag.right, lessThanOrEqualTo(name.left + 0.5), reason: 'the flag is before the name');
    });

    testWidgets('a room with no country hands the place no country (the place decides, the row draws nothing of its own)', (tester) async {
      await _pump(tester, _room(country: null));
      expect(flags.single['iso'], isNull);
      expect(flags.single['countryId'], isNull);
    });
  });
}
