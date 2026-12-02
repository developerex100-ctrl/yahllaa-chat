// One stage per room: the entry through the manager (a second tap on the same room from the home) and the re-open of a minimized room never push a
// second room route on top of the one already shown; and a bounded exit that gave up while still queued still runs the caller's next step.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/room_routes.dart';
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/features/room/room_state_manager.dart';

class _Runtime implements RoomRuntime {
  final List<Completer<void>> teardowns = [];

  @override
  bool get anyRoomScreenMounted => false;
  @override
  String get currentRoomOwnerId => '7';
  @override
  String get currentRoomId => '40';
  @override
  void prepareRoomData(Object room) {}
  @override
  void dispatchEnterRoomAtTap(BuildContext context, Object room) {}
  @override
  bool restoreMinimizedAudioRoom() => false;
  @override
  bool restoreMinimizedLiveRoom() => false;
  @override
  Future<void> waitForExitRoomComplete() async {}
  @override
  void completeExitRoom({bool success = true}) {}
  @override
  void abandonExit(int roomId) {}
  @override
  Future<void> tearDownForSwitch(int oldRoomId) async {}
  @override
  Future<void> tearDownForExit(int roomId, {bool Function()? isCurrent}) {
    final c = Completer<void>();
    teardowns.add(c);
    return c.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final observer = NavObserver();
  late _Runtime runtime;
  RoomRuntime? previous;

  setUp(() {
    previous = RoomRuntime.instance;
    runtime = _Runtime();
    RoomRuntime.instance = runtime;
    MyDataModel.fromJson({'id': 42});
    RoomSession.instance.reset();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    NavObserver.currentRoute.value = Routes.layout;
  });

  tearDown(() async {
    await di.reset();
    RoomRuntime.instance = previous;
    RoomSession.instance.reset();
    MyDataModel.getInstance().clearInstance();
    RoomStateManager().stateNotifier.value = RoomStateType.none;
  });

  Future<void> app(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        navigatorObservers: [observer],
        initialRoute: Routes.layout,
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (_) => Text(s.name == Routes.layout ? 'layout' : 'room ${s.name}'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  int stages() {
    var n = 0;
    navKey.currentState!.popUntil((r) {
      if (RoomRoutes.isStageRoute(r.settings.name)) n++;
      return r.isFirst;
    });
    return n;
  }

  // The routes are only counted at the end of a test: popUntil leaves the stack on its first route.

  testWidgets('a second tap on the room already shown (entry through the manager) pushes no second stage', (tester) async {
    await app(tester);
    final manager = RoomStateManager();
    manager.onRoomEntered(40, false);
    manager.stateNotifier.value = RoomStateType.none; // the state was let go of, the room route is still the one on top
    navKey.currentState!.pushNamed(RoomRoutes.roomScreen);
    await tester.pumpAndSettle();

    final result = await manager.navigateToRoom(RoomEntryRequest(
      context: navKey.currentContext!,
      roomData: const RoomEntity(id: 40, ownerId: 7),
      isLive: false,
    ));
    await tester.pumpAndSettle();

    expect(result.success, isTrue, reason: '${result.errorMessage}');
    expect(stages(), 1);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('re-opening a minimized room already on screen pushes no second stage, and one that is not on screen is pushed once', (tester) async {
    await app(tester);
    final manager = RoomStateManager();
    manager.onRoomEntered(40, true);
    manager.stateNotifier.value = RoomStateType.videoMinimized;

    manager.reopenCurrentRoom(navKey.currentContext!);
    await tester.pumpAndSettle();
    final routeName = NavObserver.currentRoute.value;
    expect(RoomRoutes.isStageRoute(routeName), isTrue, reason: 'not on screen: re-opened');

    manager.reopenCurrentRoom(navKey.currentContext!);
    await tester.pumpAndSettle();
    expect(stages(), 1);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('a bounded exit that gave up while still queued runs the caller\'s next step once', (tester) async {
    await app(tester);
    final manager = RoomStateManager();
    manager.onRoomEntered(1, false);
    unawaited(manager.exitRoom(navKey.currentContext!)); // holds the lock, hangs
    await tester.pump(const Duration(seconds: 1));

    var calls = 0;
    final queued = manager.exitRoomBounded(navKey.currentContext!, limit: const Duration(seconds: 1), callback: () => calls++);
    await tester.pump(const Duration(seconds: 2));
    await queued;
    expect(calls, 1);

    await tester.pump(const Duration(seconds: 30));
    expect(calls, 1, reason: 'the cancelled request does nothing when it wakes');
  });
}
