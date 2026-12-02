import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/services/auth_service.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/engine/shared_wire_routes.dart';
import 'package:general/src/features/room/presentation/room_realtime_events.dart';
import 'package:general/src/features/room/room_routes.dart';
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/features/room/room_state_manager.dart';

/// Every place the room sends the user out by itself (kicked, a banned admin, a banned device, the room banned or deleted by the admin, the room
/// not available any more, the room refusing the entry) closes the room whatever the leave does: the leave of the engine that never answers must not
/// leave the user in a room that was closed on them. Each path is driven through its real handler, with a runtime whose teardown never completes.
class _HungRuntime implements RoomRuntime {
  late final Completer<void> never = Completer<void>();
  final List<int> abandoned = [];

  @override
  Future<void> tearDownForExit(int roomId, {bool Function()? isCurrent}) => never.future;

  @override
  void abandonExit(int roomId) => abandoned.add(roomId);

  @override
  Future<void> waitForExitRoomComplete() async {}

  @override
  void completeExitRoom({bool success = true}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _HungRuntime runtime;
  RoomRuntime? previous;
  BuildContext? roomContext;

  setUp(() {
    previous = RoomRuntime.instance;
    runtime = _HungRuntime();
    RoomRuntime.instance = runtime;
    MyDataModel.fromJson({'id': 42});
    RoomSession.instance.reset();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
  });

  tearDown(() async {
    await di.reset();
    RoomRuntime.instance = previous;
    roomWireRoutes.clear();
    RoomSession.instance.reset();
    MyDataModel.getInstance().clearInstance();
    RoomStateManager().stateNotifier.value = RoomStateType.none;
  });

  RoomWireRouteHandler route(String id) => sharedRoomWireRoutes.firstWhere((r) => r.id == id).create(RoomWireContext(
        roomId: '40',
        userModelId: '42',
        isHost: false,
        tickerProvider: const TestVSync(),
      ));

  CategorizedMessage msg(String type, Map<String, dynamic> content) => CategorizedMessage(
        messageType: type,
        payload: {'messageContent': content},
        fromServer: true,
      );

  /// layout -> room, with the user in room 40 (the room's own route is under the user's feet).
  Future<void> inTheRoom(WidgetTester tester) async {
    RoomStateManager().onRoomEntered(40, false);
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
              if (settings.name == Routes.layout) {
                return Scaffold(body: TextButton(onPressed: () => Navigator.pushNamed(c, RoomRoutes.roomScreen), child: const Text('home')));
              }
              if (settings.name == Routes.welcome) return const Text('welcome');
              roomContext = c;
              return const Scaffold(body: Text('in the room'));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('home'));
    await tester.pumpAndSettle();
    expect(find.text('in the room'), findsOneWidget);
  }

  /// The leave never answers: the room is still closed by the end of the budget, and the manager has let it go.
  Future<void> expectClosedDespiteTheLeave(WidgetTester tester, {String? reachedPage}) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    // a pop scheduled for after the frame (the room ban's) needs a frame to run in
    for (var i = 0; i < 3; i++) {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('in the room'), findsNothing, reason: 'the room is closed though the leave never answered');
    expect(find.text(reachedPage ?? 'home'), findsOneWidget);
    expect(RoomStateManager().currentRoomId, isNull);
    expect(runtime.abandoned, [40]);
    await tester.pump(const Duration(seconds: 30));
  }

  group('the shared wire routes', () {
    testWidgets('the room is deleted by the admin', (tester) async {
      await inTheRoom(tester);
      route('room_core.state').handle(msg('deletedRoom', {'roomId': '40'}), roomContext);
      await expectClosedDespiteTheLeave(tester);
    });

    testWidgets('the room is banned by the admin (this room)', (tester) async {
      await inTheRoom(tester);
      route('room_core.state').handle(msg('banRoom', {'roomId': '40'}), roomContext);
      await expectClosedDespiteTheLeave(tester);
    });

    testWidgets('the room is banned, but it is another room: nothing happens', (tester) async {
      await inTheRoom(tester);
      route('room_core.state').handle(msg('banRoom', {'roomId': '999'}), roomContext);
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      expect(find.text('in the room'), findsOneWidget);
      expect(RoomStateManager().currentRoomId, 40);
    });

    testWidgets('the user is kicked out of the room', (tester) async {
      await inTheRoom(tester);
      route('room_core.user').handle(msg('kickVisitorOut', {'visitorId': '42', 'duration': '30'}), roomContext);
      await expectClosedDespiteTheLeave(tester);
    });

    testWidgets('the kick is for somebody else: the user stays', (tester) async {
      await inTheRoom(tester);
      route('room_core.user').handle(msg('kickVisitorOut', {'visitorId': '7', 'duration': '30'}), roomContext);
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      expect(find.text('in the room'), findsOneWidget);
    });

    testWidgets('the user is removed from the room\'s admins', (tester) async {
      await inTheRoom(tester);
      route('room_core.user').handle(msg('banAdmin', {'adminId': '42'}), roomContext);
      await expectClosedDespiteTheLeave(tester);
    });

    testWidgets('the room refuses the entry (unable to enter): the room page is popped', (tester) async {
      await inTheRoom(tester);
      route('room_core.user').handle(msg('unableToEnterRoom', {'user_id': '42'}), roomContext);
      await expectClosedDespiteTheLeave(tester);
    });

    testWidgets('the device is banned: the user is signed out of a room that did not answer', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (_) async => null,
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), null));
      await SecureTokenStore.savePrimaryToken('token');
      expect(AuthService().isAuthenticated, isTrue);
      await inTheRoom(tester);
      route('room_core.user').handle(msg('banDevice', {'userId': '42', 'reason_ar': 'x', 'reason_en': 'x', 'duration': '1'}), roomContext);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      tester.binding.scheduleFrame();
      await tester.pumpAndSettle();

      expect(RoomStateManager().currentRoomId, isNull, reason: 'the room is let go of, so the sign-out that follows the exit is not held back by the leave');
      expect(runtime.abandoned, [40]);
      expect(AuthService().isAuthenticated, isFalse, reason: 'clearToken ran after the exit');
      expect(find.text('welcome'), findsOneWidget, reason: 'the stack was replaced with the welcome route');
      await tester.pump(const Duration(seconds: 30));
    });
  });

  group('the room closed from outside (the stream feature closed)', () {
    testWidgets('in the room', (tester) async {
      await inTheRoom(tester);
      roomRealtimeEvents.single.handle({"closed": true});
      await expectClosedDespiteTheLeave(tester);
    });

    testWidgets('minimized', (tester) async {
      await inTheRoom(tester);
      RoomStateManager().stateNotifier.value = RoomStateType.videoMinimized;
      roomRealtimeEvents.single.handle({"closed": true});
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(RoomStateManager.leaveBudget + const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(RoomStateManager().currentState, RoomStateType.none, reason: 'the minimized room is let go of although its leave never answered');
      await tester.pump(const Duration(seconds: 30));
    });
  });

  group('the room screen\'s own exits', () {
    // These two live in closures of the screen's build (the minimized window's close and the kit's force-exit); the screen itself needs the engine to
    // build, so they are pinned by the source: neither may be the raw exit.
    test('the mini window\'s close and the kit\'s force-exit use the bounded exit', () {
      final source = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync().replaceAll('\r\n', '\n');
      expect(source.contains('di<RoomStateManager>().exitRoomBounded(navContext)'), isTrue, reason: 'onClose of the mini window');
      expect(source.contains('await di<RoomStateManager>().exitRoomBounded(ctx);'), isTrue, reason: 'onForceExit');
      expect(source.contains('di<RoomStateManager>().exitRoom('), isFalse, reason: 'a raw exit would wait for a leave that may never answer');
    });
  });

  test('no raw exitRoom is left in the exit call sites of the room', () {
    for (final file in [
      'lib/src/features/room/engine/shared_wire_routes.dart',
      'lib/src/features/room/presentation/room_realtime_events.dart',
      'lib/src/features/room/presentation/room_controller.dart',
      'lib/src/features/room/presentation/room_handler/room_handler_screen.dart',
      'lib/src/features/room/presentation/home_actions/start_live_home_action.dart',
      'lib/src/features/room/presentation/share/open_shared_room.dart',
      'lib/src/features/room/room_stage_places.dart',
    ]) {
      final source = File(file).readAsStringSync();
      expect(RegExp(r'\.exitRoom\(').hasMatch(source), isFalse, reason: file);
    }
  });
}
