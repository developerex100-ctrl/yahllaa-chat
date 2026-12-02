import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import '../../support/settle_cache_spaces.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Loaded extends FetchUserDataBloc {
  _Loaded() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: const MyDataModel()));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  setUpAll(() async {
    // No flag place here: Places are cleared around every test, so a registration in setUpAll only lived in the first test the process ran.
    tmp = await Directory.systemTemp.createTemp('appgo_room_tap');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await settleCacheSpaces();
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    Look.reset();
    lookRegistry.clear();
    Places.clear();
  });
  tearDown(() async {
    Look.reset();
    lookRegistry.clear();
    Places.clear();
    await GetIt.instance.reset();
  });

  test('the room module itself registers every look the rooms offer (the server declares them in Modules/VoiceRooms/feature.json)', () {
    RoomModule().registerDependencies(GetIt.asNewInstance());
    final registered = {for (final e in lookRegistry.all) '${e.point}#${e.look}'};
    expect(registered.where((e) => e.startsWith('voice_rooms.home#')), {
      'voice_rooms.home#sticky_tabs',
      'voice_rooms.home#header_tabs',
      'voice_rooms.home#chip_filters',
      'voice_rooms.home#mico',
    });
    expect(registered.where((e) => e.startsWith('voice_rooms.card#')), {'voice_rooms.card#flat', 'voice_rooms.card#glass', 'voice_rooms.card#mico'});
    expect(registered.where((e) => e.startsWith('voice_rooms.header#')), {'voice_rooms.header#bar_games', 'voice_rooms.header#slim', 'voice_rooms.header#mico'});
    expect(registered.where((e) => e.startsWith('voice_rooms.controls#')), {'voice_rooms.controls#picture_icons'});
    expect(registered.where((e) => e.startsWith('voice_rooms.visitors#')), {'voice_rooms.visitors#pill'});
    expect(registered.where((e) => e.startsWith('voice_rooms.room_layout#')), {'voice_rooms.room_layout#mico'});
    expect(registered.where((e) => e.startsWith('voice_rooms.home_me#')), {'voice_rooms.home_me#sticky_tabs', 'voice_rooms.home_me#header_tabs', 'voice_rooms.home_me#chip_filters', 'voice_rooms.home_me#mico'});
  });

  group('a tap on a classic card with no tap of its own enters the room', () {
    final entered = <Object?>[];
    const room = RoomEntity(id: 7, roomId: 'r-7', name: 'Room', streamType: 'audio');

    Future<void> pump(WidgetTester tester, {VoidCallback? onTap, String? look}) async {
      entered.clear();
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_Loaded());
      Places.register(
        'room.enter',
        PlaceEntry(id: 'test', feature: 'voice_rooms', data: {
          'call': (Map<String, Object?> args) async {
            entered.add((args['room'] as RoomEntity).id);
            return <String, Object?>{};
          },
        }),
      );
      registerRoomCardLooks();
      Look.apply({if (look != null) 'voice_rooms.card': look});
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) return;
        prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      tester.view.physicalSize = const Size(400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 180, height: 240, child: RoomsCard(roomEntity: room, onTap: onTap))))),
      ));
      await tester.pump();
      await tester.tap(find.byType(RoomsCard));
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('classic', (tester) async {
      await pump(tester);
      expect(entered, [7]);
    });

    testWidgets('flat and glass keep the same default', (tester) async {
      await pump(tester, look: 'flat');
      expect(entered, [7]);
      await tester.pumpWidget(const SizedBox());
      await GetIt.instance.reset();
      Places.clear();
      await pump(tester, look: 'glass');
      expect(entered, [7]);
    });

    testWidgets('mico enters the room as well', (tester) async {
      await pump(tester, look: 'mico');
      expect(entered, [7]);
    });

    testWidgets('a tap the list brings replaces the default', (tester) async {
      var own = 0;
      await pump(tester, onTap: () => own++);
      expect(own, 1);
      expect(entered, isEmpty);
    });
  });
}
