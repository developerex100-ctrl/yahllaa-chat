// EXIT AND MINIMIZE FROM THE EXIT PANEL WORK WITHOUT PUSHER / WITH THE CHAT ANSWERING 503.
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
import 'dart:async';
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
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/features/lucky_box/lucky_box_banner_slot.dart';
import 'package:general/src/features/lucky_box/lucky_box_controller.dart';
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
  const _RoomStandIn({this.coveredByALayer = false});

  /// The room draws a transparent full-screen layer over itself (the entrance still loading its picture), with nothing ignoring the pointer.
  final bool coveredByALayer;

  @override
  Widget build(BuildContext context) {
    // like the real RoomScreen: the room cannot be popped by the back gesture, the pop asks for the exit panel
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ExitSidePanelOverlay.show(context);
      },
      child: Scaffold(
      body: Stack(children: [
        if (coveredByALayer) Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {}, child: const SizedBox.expand())),
        Align(
          alignment: Alignment.topLeft,
          child: TextButton(
            onPressed: () => ExitSidePanelOverlay.show(context),
            child: const Text('open exit panel'),
          ),
        ),
      ]),
    ));
  }
}

/// The room feature's runtime whose engine never answers: the join did not finish, so the leave has nothing to leave and never returns.
class _HungRuntime implements RoomRuntime {
  /// Made on first use, inside the test's own zone (a completer built in setUp answers outside it).
  late final Completer<void> never = Completer<void>();

  /// What the teardown does: hang, or throw.
  bool throws = false;
  final List<int> abandoned = [];
  final List<bool> askedIsCurrent = [];

  @override
  Future<void> tearDownForExit(int roomId, {bool Function()? isCurrent}) async {
    if (throws) throw StateError('the leave failed');
    await never.future;
    askedIsCurrent.add(isCurrent?.call() ?? true);
  }

  @override
  void abandonExit(int roomId) => abandoned.add(roomId);

  @override
  Future<void> waitForExitRoomComplete() async {}

  @override
  void completeExitRoom({bool success = true}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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


Future<void> _pump(WidgetTester tester, {bool layers = false}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        // the app shell: the strips are drawn over the navigator, over every route (OverlayStripHost); three lucky-box banners, never given a picture
        builder: layers
            ? (_, child) => Stack(children: [
                  child ?? const SizedBox.shrink(),
                  Builder(builder: (c) => buildLuckyBoxBanners(c, bannerBuilder: (b) => Container(height: 80, color: const Color(0x2200AAFF)))),
                ])
            : null,
        initialRoute: Routes.layout,
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => settings.name == Routes.layout
              ? Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => Navigator.pushNamed(c, RoomRoutes.roomScreen), child: const Text('home'))))
              : _RoomStandIn(coveredByALayer: layers),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('home'));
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
    di.registerSingleton<LuckyGiftAnaimationManagerBloc>(LuckyGiftAnaimationManagerBloc());
    di.registerSingleton<LuckyGiftBannerBloc>(_BannerBloc());
    LiveSessions.provide(liveSession);
    Places.register('live.route', liveRouteEntry);
  });

  tearDown(() async {
    Places.clearPlace('live.route');
    LiveSessions.clear();
    RoomData.instance.utdController?.minimize.dismiss();
    RoomData.instance.utdController = null;
    RoomStateManager().stateNotifier.value = RoomStateType.none;
    await di.reset();
  });

  testWidgets('exit: the panel and the room close', (tester) async {
    RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
    RoomData.instance.utdController = _ConnectedAudioController();
    await _pump(tester);
    await tester.tap(find.text('open exit panel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(RoomStrings.exit.tr()));
    await tester.pumpAndSettle();
    expect(find.text('open exit panel'), findsNothing, reason: 'the room is closed');
    expect(find.text('home'), findsOneWidget, reason: 'back on the page the user came from');
  });

  for (final action in ['exit', 'minimize']) {
    testWidgets('$action works with the shell layers drawn over the navigator and a full-screen layer in the room', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      RoomData.instance.utdController = _ConnectedAudioController();
      LuckyBoxVariables.activeBanners.addAll([
        for (var i = 0; i < 3; i++) {'ownerBoxUId': 'box$i'},
      ]);
      for (var i = 0; i < 3; i++) {
        LuckyBoxVariables.bannerIndexMap['box$i'] = i;
      }
      addTearDown(() {
        LuckyBoxVariables.activeBanners.clear();
        LuckyBoxVariables.bannerIndexMap.clear();
      });
      LuckyBoxVariables.activeBannersNotifier.value++;
      await _pump(tester, layers: true);
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();
      expect(find.text(RoomStrings.exit.tr()), findsOneWidget);

      await tester.tap(find.text(action == 'exit' ? RoomStrings.exit.tr() : RoomStrings.minimize.tr()));
      await tester.pumpAndSettle();

      expect(find.text(RoomStrings.exit.tr()), findsNothing, reason: 'the panel closed');
      if (action == 'exit') expect(find.text('open exit panel'), findsNothing, reason: 'the room closed');
    });
  }

  group('the engine never joined: the leave never answers', () {
    late _HungRuntime runtime;
    RoomRuntime? previous;

    setUp(() {
      previous = RoomRuntime.instance;
      runtime = _HungRuntime();
      RoomRuntime.instance = runtime;
    });

    tearDown(() {
      RoomRuntime.instance = previous;
    });

    // The room is the FIRST route of the stack (the app opened into it, or the stack was replaced on the way in): popUntil stops at it.
    Future<void> pumpRoomFirst(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            navigatorKey: navKey,
            initialRoute: RoomRoutes.roomScreen,
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => settings.name == Routes.layout ? const Scaffold(body: Text('home')) : const _RoomStandIn(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('exit: the user is out of the room within a second, whatever the leave does', (tester) async {
      RoomStateManager().onRoomEntered(4021, false);
      RoomData.instance.utdController = _ConnectedAudioController();
      await pumpRoomFirst(tester);
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(RoomStrings.exit.tr()));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('open exit panel'), findsNothing, reason: 'the room is closed though the leave never answered');
      expect(find.text('home'), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('exit: when the leave does not answer in time the room is let go of: state reset, lock free', (tester) async {
      RoomStateManager().onRoomEntered(4021, false);
      RoomData.instance.utdController = _ConnectedAudioController();
      await pumpRoomFirst(tester);
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(RoomStrings.exit.tr()));
      await tester.pump(const Duration(seconds: 1));
      expect(RoomStateManager().currentState, isNot(RoomStateType.none), reason: 'still inside the budget');

      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(RoomStateManager().currentState, RoomStateType.none);
      expect(RoomStateManager().currentRoomId, isNull);
      expect(RoomStateManager().isOperationInProgress, isFalse, reason: 'the next entry does not wait on a lock that never frees');
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a leave that answers late does not touch the room entered since: state, id and lock stay the new rooms', (tester) async {
      RoomStateManager().onRoomEntered(4021, false);
      RoomData.instance.utdController = _ConnectedAudioController();
      await pumpRoomFirst(tester);
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(RoomStrings.exit.tr()));
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(RoomStateManager().currentRoomId, isNull);

      // the next room is entered; then the old leave finally answers
      RoomStateManager().onRoomEntered(777, false);
      runtime.never.complete();
      await tester.pump(const Duration(seconds: 1));

      expect(RoomStateManager().currentRoomId, 777, reason: 'the late leave of room 4021 left room 777 alone');
      expect(RoomStateManager().currentState, RoomStateType.audioActive);
      expect(runtime.askedIsCurrent, [false], reason: 'the runtime was told, between its steps, that this exit is not the current one');
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a teardown stuck before the audio step: after the budget the seat and the audio session of that room are let go of', (tester) async {
      RoomStateManager().onRoomEntered(4021, false);
      RoomData.instance.utdController = _ConnectedAudioController();
      await pumpRoomFirst(tester);
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(RoomStrings.exit.tr()));
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(runtime.abandoned, [4021]);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a leave that throws: the room is closed, the state reset, the seat and audio let go of', (tester) async {
      runtime.throws = true;
      RoomStateManager().onRoomEntered(4021, false);
      RoomData.instance.utdController = _ConnectedAudioController();
      await pumpRoomFirst(tester);
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(RoomStrings.exit.tr()));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('open exit panel'), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(RoomStateManager().currentState, RoomStateType.none);
      expect(runtime.abandoned, [4021]);
      expect(RoomStateManager().isOperationInProgress, isFalse);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('exit from a live opened from the streams page comes back to the streams page, not to the layout', (tester) async {
      RoomStateManager().onRoomEntered(4021, false);
      RoomData.instance.utdController = _ConnectedAudioController();
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            navigatorKey: navKey,
            initialRoute: Routes.layout,
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              settings: settings,
              builder: (c) {
                final name = settings.name;
                if (name == Routes.layout) return Scaffold(body: TextButton(onPressed: () => Navigator.pushNamed(c, RoomRoutes.streamsPage!), child: const Text('layout')));
                if (name == RoomRoutes.streamsPage) return Scaffold(body: TextButton(onPressed: () => Navigator.pushNamed(c, RoomRoutes.roomScreen), child: const Text('streams')));
                return const _RoomStandIn();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('layout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('streams'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open exit panel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(RoomStrings.exit.tr()));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('streams'), findsOneWidget, reason: 'back on the page the live was opened from');
      expect(find.text('layout'), findsNothing);
      await tester.pump(const Duration(seconds: 30));
    });
  });
}

