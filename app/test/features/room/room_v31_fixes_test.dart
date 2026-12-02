import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/payload_flag/payload_flag.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/ui/app_button.dart';
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/component/widgets/room_background.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_overlay.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_state.dart';
import 'package:general/src/features/room/presentation/engine_state/room_offline_bottom_bar.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_state.dart';
import 'package:general/src/features/room/presentation/my_rooms/my_room_card.dart';
import 'package:general/src/features/room/room_panel.dart';
import 'package:general/src/features/room/room_routes.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:get_it/get_it.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

/// v31 (Dina's shots, Khaled's review): the room when the engine is not reachable, the create-room card of the mine tab, and the bottom tabs
/// that vanished after leaving a room.

String source(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');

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

class _MyRoomsUc implements FetchMyRoomDataUc {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _MyRoomsBloc extends FetchMyRoomDataBloc {
  _MyRoomsBloc() : super(fetchMyRoomDataUc: _MyRoomsUc());

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(FetchMyRoomDataState s) => emit(s);
}

void main() {
  Widget host(Widget child, {RouteFactory? onGenerateRoute}) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          onGenerateRoute: onGenerateRoute,
          home: Scaffold(body: Stack(children: [child])),
        ),
      );

  UTDRoomMode mode() => const UTDRoomMode(id: '3', seatCount: 9, rows: [
        [0],
        [1, 2, 3, 4],
        [5, 6, 7, 8],
      ]);

  Widget overlay(RoomEngineState state, {VoidCallback? onRetry}) => RoomEngineOverlay(
        state: state,
        mode: mode(),
        topOffset: () => 100,
        onRetry: onRetry ?? () {},
        bottomBar: const RoomOfflineBottomBar(),
      );

  setUp(() {
    RoomBackground.imgBackground.value = '';
    RoomPanel.defaultBackground = '';
  });

  group('the notice over the room picture (1)', () {
    testWidgets('its ink is fixed white in both looks: the title white, the line and the mic white at 80%', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = RoomEngineState()..failed();
      await tester.pumpWidget(host(overlay(state)));
      await tester.pump();

      final title = tester.widget<Text>(find.byKey(const ValueKey('room_engine_notice_title')));
      final line = tester.widget<Text>(find.byKey(const ValueKey('room_engine_notice_message')));
      final mic = tester.widget<Icon>(find.byKey(const ValueKey('room_engine_notice_icon')));
      expect(title.style!.color, ColorManager.white);
      expect(line.style!.color, ColorManager.white.withValues(alpha: 0.8));
      expect(mic.color, ColorManager.white.withValues(alpha: 0.8));
      state.dispose();
    });
  });

  group('the bottom bar without the engine (2)', () {
    testWidgets('the message box is a 44 pill on the cover scrim with a clipped 14 hint and no automatic underline', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(const RoomOfflineBottomBar()));

      final box = tester.widget<Container>(find.byKey(const ValueKey('room_offline_write_box')));
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, AppRole.coverScrim);
      expect((decoration.border! as Border).top.color, AppRole.coverScrimBorder);
      expect(tester.getSize(find.byKey(const ValueKey('room_offline_write_box'))).height, 44.h);

      final hint = tester.widget<Text>(find.text(RoomStrings.engineBarWrite));
      expect(hint.overflow, TextOverflow.clip, reason: 'a hint that does not fit is cut, never shown with dots');
      expect(hint.style!.decoration, TextDecoration.none);
      expect(hint.style!.fontSize, 14.sp);
      // a Material above it: without one the framework draws a huge yellow-underlined line
      expect(find.descendant(of: find.byType(RoomOfflineBottomBar), matching: find.byType(Material)), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the mute and more circles are the kit cover buttons', (tester) async {
      await tester.pumpWidget(host(const RoomOfflineBottomBar()));

      final buttons = tester.widgetList<AppIconButton>(find.byType(AppIconButton)).toList();
      expect(buttons, hasLength(2));
      expect(buttons.every((b) => b.onCover), isTrue);
    });
  });

  group('try again keeps the room (3, 5)', () {
    testWidgets('the room\'s own layer stays up, with the background, while the engine is asked again, and goes when it connects', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = RoomEngineState()..failed();
      await tester.pumpWidget(host(overlay(state, onRetry: () => state.retry())));
      await tester.pump();

      await tester.tap(find.text(RoomStrings.engineRetry));
      await tester.pump();

      expect(state.status, RoomEngineStatus.connecting);
      expect(find.byKey(const ValueKey('room_engine_failed')), findsOneWidget, reason: 'no drop to the kit\'s grey connecting skeleton');
      expect(find.byKey(const ValueKey('room_built_in_background')), findsNothing, reason: 'the app has no background of its own');
      expect(find.byKey(const ValueKey('room_offline_bottom_bar')), findsOneWidget);
      expect(tester.widget<AppButton>(find.byType(AppButton)).isLoading, isTrue);

      state.connected();
      await tester.pump();
      expect(find.byKey(const ValueKey('room_engine_failed')), findsNothing);
      state.dispose();
    });

    testWidgets('the first connect (never failed) still draws nothing: the kit draws it', (tester) async {
      final state = RoomEngineState()..startConnecting();
      await tester.pumpWidget(host(overlay(state)));
      expect(find.byKey(const ValueKey('room_engine_failed')), findsNothing);
      state.dispose();
    });
  });

  group('the create card of the mine tab (4)', () {
    setUp(() {
      MyDataModel.fromJson(const {'id': 42});
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedUser());
    });

    tearDown(() async {
      MyDataModel.getInstance().clearInstance();
      await GetIt.instance.reset();
    });

    Future<List<String?>> tapAndCollect(WidgetTester tester, Finder target) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bloc = _MyRoomsBloc();
      GetIt.instance.registerSingleton<FetchMyRoomDataBloc>(bloc);
      final opened = <String?>[];
      await tester.pumpWidget(host(
        const MyRoomCard(),
        onGenerateRoute: (settings) {
          opened.add(settings.name);
          return MaterialPageRoute(settings: settings, builder: (_) => const SizedBox());
        },
      ));
      bloc.put(const FetchMyRoomDataState(requestState: RequestState.loaded));
      await tester.pump();
      await tester.tap(target.first, warnIfMissed: false);
      await tester.pump();
      tester.takeException();
      return opened;
    }

    testWidgets('the create button opens the create-room page', (tester) async {
      final opened = await tapAndCollect(tester, find.text(RoomStrings.createMyRoom));
      expect(opened, contains(RoomRoutes.createRoomPage));
    });

    testWidgets('the whole card opens it too', (tester) async {
      final opened = await tapAndCollect(tester, find.byKey(const ValueKey('my_room_create_card')));
      expect(opened, contains(RoomRoutes.createRoomPage));
    });
  });

  group('the bottom tabs after entering a room (5)', () {
    tearDown(PayloadKeys.clear);

    test('a switch the answer does not carry keeps its value when the answer is a room entry', () {
      final reels = PayloadFlag('reel_status', null)..listen();
      PayloadKeys.deliver({'reel_status': true});
      expect(reels.value, isTrue);

      PayloadKeys.deliverPresent({'room_id': 1});
      expect(reels.value, isTrue, reason: 'a room entry has no reel_status: the reels tab stays');

      PayloadKeys.deliverPresent({'reel_status': false});
      expect(reels.value, isFalse, reason: 'a key the answer does carry still lands');
    });

    test('the last app-check answer stays as it was after a room entry', () {
      final reels = PayloadFlag('reel_status', null)..listen();
      PayloadKeys.deliver({'reel_status': true});

      PayloadKeys.deliverPresent({'room_id': 1});

      expect(PayloadKeys.lastAnswer('reel_status'), isTrue, reason: 'a fallback key reads the app-check answer, not the room one');
      expect(PayloadKeys.lastAnswer('room_id'), isNull);
      expect(reels.value, isTrue);
    });

    test('a key the answer carries with null still reaches its owner (it falls back to what the last app-check said)', () {
      final reels = PayloadFlag('reel_status', null, fallbackKey: 'reels_other')..listen();
      PayloadKeys.deliver({'reel_status': false, 'reels_other': true});
      expect(reels.value, isFalse);

      PayloadKeys.deliverPresent({'reel_status': null});

      expect(reels.value, isTrue, reason: 'present with null is delivered; only an absent key is left alone');
    });

    test('the old call closed it (the shape of the defect)', () {
      final reels = PayloadFlag('reel_status', null)..listen();
      PayloadKeys.deliver({'reel_status': true});
      PayloadKeys.deliver({'room_id': 1});
      expect(reels.value, isFalse);
    });

    test('EnterRoomModel.fromJson no longer delivers to every switch', () {
      final reels = PayloadFlag('reel_status', null)..listen();
      PayloadKeys.deliver({'reel_status': true});
      try {
        EnterRoomModel.fromJson(const {});
      } catch (_) {
        // a bare answer may fail to parse further down; the delivery is the first line of the factory
      }
      expect(reels.value, isTrue);
    });
  });

  group('the room name in the header (3 of Khaled)', () {
    test('ends with an ellipsis in the reader\'s direction, not a left-to-right scrolling line', () {
      final header = source('lib/src/features/room/presentation/component/room_header/owner_room/owner_room.dart');
      expect(header, contains("ValueKey('room_header_name')"));
      expect(header, contains('TextOverflow.ellipsis'));
      expect(header, isNot(contains('TextScroll(')));
      expect(header, isNot(contains('textDirection: TextDirection.ltr')));
    });
  });
}
