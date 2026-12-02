// A room pushed twice stacks two room routes; leaving closed one and left the user inside the other (Tego 1.0.45).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/component/room_header/exit_room/exit_panel.dart';
import 'package:general/src/features/room/room_routes.dart';
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/room_params.dart';

/// An engine whose leave never answers (offline): the bounded exit has to let go of it.
class _HungRuntime implements RoomRuntime {
  int teardowns = 0;
  @override
  Future<void> tearDownForExit(int roomId, {bool Function()? isCurrent}) {
    teardowns++;
    return Completer<void>().future;
  }

  @override
  void abandonExit(int roomId) {}
  @override
  Future<void> waitForExitRoomComplete() async {}
  @override
  void completeExitRoom({bool success = true}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testKey = GlobalKey<NavigatorState>();
  final observer = NavObserver();

  setUp(() {
    MyDataModel.fromJson({'id': 42});
    RoomSession.instance.reset();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    NavObserver.currentRoute.value = Routes.layout;
  });

  tearDown(() async {
    await di.reset();
    RoomSession.instance.reset();
    MyDataModel.getInstance().clearInstance();
    RoomStateManager().stateNotifier.value = RoomStateType.none;
  });

  Future<void> app(WidgetTester tester, {String first = Routes.layout}) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        navigatorKey: testKey,
        navigatorObservers: [observer],
        initialRoute: first,
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (_) => Text(s.name == Routes.layout ? 'layout' : s.name == Routes.welcome ? 'welcome' : 'room ${s.name}'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  RoomParameter param() => RoomParameter(
        roomId: '40',
        ownerId: '1',
        myDataModel: MyDataModel.getInstance(),
        isLocked: true,
        isHost: false,
      );

  testWidgets('entering the same room twice pushes one room route', (tester) async {
    await app(tester);
    final ctx = testKey.currentContext!;
    RoomStateManager().pushRoomScreen(context: ctx, roomId: 40, isLive: false, parameter: param());
    await tester.pumpAndSettle();
    RoomStateManager().pushRoomScreen(context: ctx, roomId: 40, isLive: false, parameter: param());
    await tester.pumpAndSettle();

    var rooms = 0;
    testKey.currentState!.popUntil((r) {
      if (r.settings.name == RoomRoutes.roomScreen) rooms++;
      return false || r.isFirst;
    });
    expect(rooms, 1);
  });

  testWidgets('two room routes stacked: closeRoomRoutes closes both and lands on the layout', (tester) async {
    await app(tester);
    RoomStateManager().onRoomEntered(40, false);
    final nav = testKey.currentState!;
    nav.pushNamed(RoomRoutes.roomScreen);
    nav.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();
    expect(NavObserver.currentRoute.value, RoomRoutes.roomScreen);

    await closeRoomRoutes(testKey.currentContext!);
    await tester.pumpAndSettle();

    expect(find.text('layout'), findsOneWidget);
    expect(find.textContaining('room '), findsNothing);
    final names = <String?>[];
    nav.popUntil((r) { names.add(r.settings.name); return r.isFirst; });
    expect(names, [Routes.layout, '/'], reason: 'no room route is left under the layout');
  });

  testWidgets('two room routes and the first route is a room: the stack is replaced with the layout', (tester) async {
    await app(tester, first: RoomRoutes.roomScreen);
    RoomStateManager().onRoomEntered(40, false);
    testKey.currentState!.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();

    await closeRoomRoutes(testKey.currentContext!);
    await tester.pumpAndSettle();

    expect(find.text('layout'), findsOneWidget);
    expect(testKey.currentState!.canPop(), isFalse);
  });

  testWidgets('the app navigator is not mounted: the panel root navigator closes both stacked rooms', (tester) async {
    // a navigator that is NOT the app's testKey: SafeNavigator.context is null
    final local = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    late BuildContext panelCtx;
    await tester.pumpWidget(MaterialApp(
      navigatorKey: local,
      initialRoute: Routes.layout,
      onGenerateRoute: (s) => MaterialPageRoute<void>(
        settings: s,
        builder: (c) {
          panelCtx = c;
          return Text(s.name == Routes.layout ? 'layout' : 'room ${s.name}');
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(SafeNavigator.context, isNull);
    RoomStateManager().onRoomEntered(40, false);
    local.currentState!.pushNamed(RoomRoutes.roomScreen);
    local.currentState!.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();

    await closeRoomRoutes(exitNavContext(panelCtx));
    await tester.pumpAndSettle();

    expect(find.text('layout'), findsOneWidget);
    expect(find.textContaining('room '), findsNothing);
  });

  testWidgets('no room id (state none) and the room is the first route: the stack is still replaced with the layout', (tester) async {
    await app(tester);
    testKey.currentState!.pushNamedAndRemoveUntil(RoomRoutes.roomScreen, (_) => false);
    await tester.pumpAndSettle();
    expect(RoomStateManager().isActive, isFalse);

    await closeRoomRoutes(testKey.currentContext!);
    await tester.pumpAndSettle();

    expect(find.text('layout'), findsOneWidget);
  });

  testWidgets('offline (connectivity false): the exit still closes the room and lands on the layout', (tester) async {
    final previous = RoomRuntime.instance;
    RoomRuntime.instance = _HungRuntime();
    addTearDown(() => RoomRuntime.instance = previous);
    await app(tester);
    RoomStateManager().onRoomEntered(40, false);
    testKey.currentState!.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();

    final exit = leaveRoomFromPanel(testKey.currentContext!, connected: false);
    await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
    await exit;
    await tester.pumpAndSettle();

    expect(find.text('layout'), findsOneWidget);
    expect(find.textContaining('room '), findsNothing);
    expect(RoomStateManager().currentRoomId, isNull);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('the app testKey belongs to ANOTHER navigator than the one with the panel and the room: the exit closes the room all the same', (tester) async {
    final runtime = _HungRuntime();
    final previous = RoomRuntime.instance;
    RoomRuntime.instance = runtime;
    addTearDown(() => RoomRuntime.instance = previous);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final inner = GlobalKey<NavigatorState>();
    late BuildContext panelCtx;
    // outer navigator = the global testKey (what SafeNavigator reads), with one route that hosts a nested navigator: layout -> room -> room
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navKey,
      home: Navigator(
        key: inner,
        initialRoute: Routes.layout,
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (c) {
            panelCtx = c;
            return Text(s.name == Routes.layout ? 'layout' : 'room ${s.name}');
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    RoomStateManager().onRoomEntered(40, false);
    inner.currentState!.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();
    expect(find.text('room ${RoomRoutes.roomScreen}'), findsOneWidget);
    expect(SafeNavigator.state, isNot(same(inner.currentState)));

    final exit = leaveRoomFromPanel(panelCtx, connected: true);
    await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
    await exit;
    await tester.pumpAndSettle();

    expect(find.text('layout'), findsOneWidget);
    expect(find.textContaining('room /'), findsNothing);
    expect(runtime.teardowns, 1);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('the room cannot be left (the layout cannot be built): pop failed is traced and the teardown is NOT run', (tester) async {
    final runtime = _HungRuntime();
    final previous = RoomRuntime.instance;
    RoomRuntime.instance = runtime;
    addTearDown(() => RoomRuntime.instance = previous);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    late BuildContext panelCtx;
    // only the room can be built: nothing to land on
    await tester.pumpWidget(MaterialApp(
      navigatorKey: testKey,
      onGenerateRoute: (s) => s.name == RoomRoutes.roomScreen || s.name == '/'
          ? MaterialPageRoute<void>(
              settings: s,
              builder: (c) {
                panelCtx = c;
                return const Text('the room');
              })
          : null, // the layout cannot be built
    ));
    await tester.pumpAndSettle();
    testKey.currentState!.pushNamedAndRemoveUntil(RoomRoutes.roomScreen, (_) => false);
    await tester.pumpAndSettle();
    RoomStateManager().onRoomEntered(40, false);

    // the stack cannot be replaced with the layout either (the navigator refuses it)
    final nav = testKey.currentState!;
    expect(nav.canPop(), isFalse);
    await leaveRoomFromPanel(panelCtx, connected: true);
    await tester.pumpAndSettle();
    expect(find.text('the room'), findsOneWidget);
    expect(runtime.teardowns, 0, reason: 'a room still on screen is not torn down');
    expect(RoomStateManager().currentRoomId, 40);
  });

  testWidgets('no live feature (the lives page is null) and the exit panel (a route with no name) on top: the panel and the room are both closed', (tester) async {
    expect(RoomRoutes.streamsPage, isNull, reason: 'a client build without the live feature');
    await app(tester);
    RoomStateManager().onRoomEntered(40, false);
    testKey.currentState!.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();
    // the exit panel is a showGeneralDialog route: it has no name
    unawaited(showGeneralDialog<void>(
      context: testKey.currentContext!,
      barrierDismissible: true,
      barrierLabel: 'panel',
      pageBuilder: (_, __, ___) => const Text('panel'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('panel'), findsOneWidget);

    final closed = await closeRoomRoutes(testKey.currentContext!, replaceWith: (_) => throw StateError('the pop alone has to close them'));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(find.text('panel'), findsNothing);
    expect(find.text('layout'), findsOneWidget);
    expect(find.textContaining('room /'), findsNothing);
  });
}
