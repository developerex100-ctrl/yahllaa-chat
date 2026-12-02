// MINIMIZING FROM THE EXIT PANEL MUST CAPTURE THE **ROOM'S** ROUTE.
//
// Real user report (2026-09-21): shrink a live stream, the floating window
// appears, tap it to come back — the window vanishes, nothing is restored, the
// audio keeps playing, and no further stream can be entered.
//
// The whole chain starts here. `ExitPanel._onKeep` popped its own panel and
// then handed the SAME (already popped, dialog-level) context to the kit's
// `minimize.startMinimize(context)`. The kit captures the restore target with
// `ModalRoute.of(context)?.settings.name`, and the exit panel is a
// `showGeneralDialog` route with no `settings.name` — so the captured name is
// `null`, and `restore()` can never push anything back. It still flips the
// overlay state machine out of `minimizing` first, which is why the floating
// window disappears on the tap that was supposed to bring the room back.
//
// The room route DOES have a name (`room_module.generateRoute` returns a
// `MaterialPageRoute(settings: settings)` for both `RoomRoutes.roomScreen` and
// `LiveRoutes.liveRoomScreen`) — the app was simply capturing the wrong route.
//
// This test pins the capture for both rooms. The screen stand-in below plays
// the part the real `LiveRoomScreen` / `RoomScreen` play: it lives under the
// named room route and opens the exit panel from its own context, exactly as
// `LiveRoomHeader` / `RoomHeader` do.

import 'package:general/src/features/live/live_route_place.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/live/live_routes.dart';
import 'package:general/src/features/room/room_routes.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:general/src/features/room_pk/presentation/pk_functions.dart';
import 'dart:convert';
import 'dart:io';

// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/components/utd_stream/live_session.dart';
import 'package:general/src/features/live/live_session_impl.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/presentation/component/room_header/exit_room/exit_side_panel_overlay.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_bloc.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_bloc.dart';
import 'package:general/src/features/room/room.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' as audio;
import 'package:utd_live_room_kit/utd_live_room_kit.dart' as live;

/// A live controller that reports itself connected without any engine:
/// `startMinimize` refuses to run on a disconnected controller, and the route
/// capture is the only thing under test here.
class _ConnectedLiveController extends live.UTDRoomController {
  _ConnectedLiveController() : super(tokenProvider: (_) async => throw const live.UTDTokenDeniedException());

  @override
  bool get isConnected => true;
}

/// Same, for the audio room — it shares the very same call site.
class _ConnectedAudioController extends audio.UTDRoomController {
  _ConnectedAudioController() : super(tokenProvider: (_) async => throw const audio.UTDTokenDeniedException());

  @override
  bool get isConnected => true;
}

class _HomeBloc extends Cubit<HomeState> implements HomeBloc {
  _HomeBloc()
      : super(HomeState(
          popularScrollCtrl: ScrollController(),
          globalScrollCtrl: ScrollController(),
          followScrollCtrl: ScrollController(),
          friendsScrollCtrl: ScrollController(),
          filterScrollCtrl: ScrollController(),
          lastCreateScrollCtrl: ScrollController(),
        ));

  @override
  void add(HomeEvent event) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The panel's teardown pokes this bloc; nothing here asserts on it.
class _BannerBloc extends Fake implements LuckyGiftBannerBloc {
  @override
  void add(Object? event) {}
}

class _UserBloc extends Cubit<FetchUserDataState> implements FetchUserDataBloc {
  _UserBloc() : super(const FetchUserDataState(userEntity: MyDataEntity()));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Stands in for the room screen: it sits under the named room route and opens
/// the exit panel from its own context — the same thing the real room headers
/// do.
class _RoomStandIn extends StatelessWidget {
  const _RoomStandIn();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => ExitSidePanelOverlay.show(context),
          child: const Text('open exit panel'),
        ),
      ),
    );
  }
}

void _loadEnglish() {
  final path = File('assets/translations/en.json');
  Localization.load(
    const Locale('en'),
    translations: Translations(
      path.existsSync()
          ? jsonDecode(path.readAsStringSync()) as Map<String, dynamic>
          : <String, dynamic>{},
    ),
  );
}

Future<void> _pumpRoom(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        initialRoute: LiveRoutes.liveRoomScreen,
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const _RoomStandIn(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the exit panel and taps its "minimize" action.
Future<void> _minimizeFromTheExitPanel(WidgetTester tester) async {
  await tester.tap(find.text('open exit panel'));
  await tester.pumpAndSettle();

  await tester.tap(find.text(RoomStrings.minimize.tr()));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _loadEnglish();
    PkController.isPK.value = false;
    RoomData.instance.room = EnterRoomModel(id: 4021, ownerId: 7, mode: '3');
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    di.registerSingleton<HomeBloc>(_HomeBloc());
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
    di.registerSingleton<GiftBloc>(GiftBloc());
    di.registerSingleton<AlphaGiftManagerBloc>(AlphaGiftManagerBloc());
    di.registerSingleton<LuckyGiftAnaimationManagerBloc>(
        LuckyGiftAnaimationManagerBloc());
    di.registerSingleton<LuckyGiftBannerBloc>(_BannerBloc());
    // The live module provides the session at app start; the minimizer reaches
    // the live room only through it.
    LiveSessions.provide(liveSession);
    Places.register('live.route', liveRouteEntry);
  });

  tearDown(() async {
    Places.clearPlace('live.route');
    LiveSessions.clear();
    // The mini-overlay state machine is a per-package process singleton: a test
    // that left it "minimizing" would make the next one's startMinimize a no-op.
    LiveRoomData.instance.liveController?.minimize.dismiss();
    RoomData.instance.utdController?.minimize.dismiss();
    LiveRoomData.instance.liveController = null;
    RoomData.instance.utdController = null;
    RoomStateManager().stateNotifier.value = RoomStateType.none;
    await di.reset();
  });

  testWidgets(
      'live: minimizing from the exit panel captures the live room route',
      (tester) async {
    RoomStateManager().stateNotifier.value = RoomStateType.videoActive;
    final controller = _ConnectedLiveController();
    LiveRoomData.instance.liveController = controller;

    await _pumpRoom(tester);
    await _minimizeFromTheExitPanel(tester);

    expect(
      controller.minimize.data?.routeName,
      LiveRoutes.liveRoomScreen,
      reason: 'the restore target must be the LIVE ROOM route, not the '
          'nameless exit-panel dialog the user tapped it from',
    );
  });

  testWidgets(
      'audio: minimizing from the exit panel captures the room route',
      (tester) async {
    RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
    final controller = _ConnectedAudioController();
    RoomData.instance.utdController = controller;

    await _pumpRoom(tester);
    await _minimizeFromTheExitPanel(tester);

    expect(
      controller.minimize.data?.routeName,
      LiveRoutes.liveRoomScreen,
      reason: 'the audio room shares this call site — it captures the room '
          'route it was opened from, never the exit-panel dialog',
    );
  });
}
