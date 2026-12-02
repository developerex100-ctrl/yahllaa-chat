// A room the engine closed when it emptied is opened again with no seat grid (seat_count 0), and every take is refused with `no_seat_grid` (kit 4.0.4).
// The host (or an admin) sets the grid up when the refusal says so, with the saved mode and seat count, and takes again: on every entry and every
// rejoin, not only the first one. Anyone else gets the refusal as it is.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/room_handler/room_handler_bloc.dart';
import 'package:general/src/features/room/engine/stream_token_service.dart';
import 'package:general/src/features/room/engine/use_case/enter_room_uc.dart';
import 'package:general/src/features/room/presentation/engine_state/room_seat_grid_setup.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

class _Repo extends Fake implements RoomCoreRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final di = GetIt.instance;
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('room_seat_grid_setup');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    unawaited(Hive.close());
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  // The kit's last seat error as the test drives it, and how many times each step ran.
  late String? error;
  late int setups;
  late int attempts;
  late bool may;
  late bool setupResult;
  late bool gridExists;
  late List<String> trace;
  late Completer<bool>? holdSetup;

  RoomSeatGridSetup make() => RoomSeatGridSetup(
        canSetup: () => may,
        lastErrorCode: () => error,
        trace: (tag, message) => trace.add('$tag $message'),
        setup: () async {
          setups++;
          if (holdSetup != null) await holdSetup!.future;
          if (setupResult) {
            error = null;
            gridExists = true;
          }
          return setupResult;
        },
      );

  /// A take that the engine refuses with `no_seat_grid` until the grid is set up, as the engine does.
  Future<bool> take() async {
    attempts++;
    if (!gridExists) {
      error = 'no_seat_grid';
      return false;
    }
    return true;
  }

  setUp(() {
    error = null;
    setups = 0;
    attempts = 0;
    may = true;
    setupResult = true;
    trace = [];
    holdSetup = null;
    gridExists = false;
  });

  group('the take (RoomSeatGridSetup.take)', () {
    test('refused for no grid, the host sets it up and takes again: seated, one setup, two attempts', () async {
      final grid = make();
      expect(await grid.take(take), isTrue);
      expect(setups, 1);
      expect(attempts, 2);
    });

    test('a seat taken the first time: no setup at all', () async {
      gridExists = true;
      final grid = make();
      expect(await grid.take(take), isTrue);
      expect(attempts, 1);
      expect(setups, 0);
    });

    test('someone who may not open the room gets the refusal: no setup, one attempt', () async {
      may = false;
      final grid = make();
      expect(await grid.take(take), isFalse);
      expect(setups, 0);
      expect(attempts, 1);
    });

    test('a refusal that is not about the grid never sets one up', () async {
      final grid = make();
      expect(await grid.take(() async {
        attempts++;
        error = 'seat_taken';
        return false;
      }), isFalse);
      expect(setups, 0);
      expect(attempts, 1);
    });

    test('a setup that fails: no second take, the refusal stands', () async {
      setupResult = false;
      final grid = make();
      expect(await grid.take(take), isFalse);
      expect(setups, 1);
      expect(attempts, 1);
    });

    test('every entry, not only the first: the room is closed and reopened again, the next take sets the grid up again', () async {
      final grid = make();
      expect(await grid.take(take), isTrue);
      expect(setups, 1);
      // the engine emptied the room and opened a new one: no grid again, and the same host comes back (or rejoins)
      gridExists = false;
      attempts = 0;
      expect(await grid.take(take), isTrue);
      expect(setups, 2, reason: 'the second entry sets the grid up again');
      expect(attempts, 2);
    });

    test('the kit says no_seat_grid on onError while the refused take asks too: one setup, not two', () async {
      holdSetup = Completer<bool>();
      final grid = make();
      final taking = grid.take(take);
      await Future<void>.delayed(Duration.zero);
      grid.onKitError('no_seat_grid');
      await Future<void>.delayed(Duration.zero);
      expect(setups, 1, reason: 'a second ask while one runs gets the same answer');
      holdSetup!.complete(true);
      expect(await taking, isTrue);
      expect(setups, 1);
    });

    test('onError with another code does nothing; with no_seat_grid a host sets up, a stranger does not', () async {
      final grid = make();
      grid.onKitError('mic_permission_denied');
      await Future<void>.delayed(Duration.zero);
      expect(setups, 0);
      grid.onKitError('no_seat_grid');
      await Future<void>.delayed(Duration.zero);
      expect(setups, 1);

      setups = 0;
      may = false;
      grid.onKitError('no_seat_grid');
      await Future<void>.delayed(Duration.zero);
      expect(setups, 0);
    });

    test('after dispose nothing is set up, and it is no longer the room on screen', () async {
      final grid = make();
      RoomSeatGridSetup.current = grid;
      grid.dispose();
      expect(RoomSeatGridSetup.current, isNull);
      expect(await grid.force(), isFalse);
      expect(setups, 0);
      grid.onKitError('no_seat_grid');
      await Future<void>.delayed(Duration.zero);
      expect(setups, 0);
    });

    test('the setup is logged without a user: its answer only', () async {
      final grid = make();
      await grid.force();
      expect(trace, ['ROOM_CONN seat grid setup ok=true']);
    });
  });

  group('the take of the room on screen (RoomSeatGridSetup.takeThroughCurrent)', () {
    tearDown(() => RoomSeatGridSetup.current = null);

    test('a setup is registered: a refused take sets the grid up and takes again', () async {
      RoomSeatGridSetup.current = make();
      expect(await RoomSeatGridSetup.takeThroughCurrent(take), isTrue);
      expect(setups, 1);
      expect(attempts, 2);
    });

    test('none is registered: the take runs once, as it is, and a refusal stands', () async {
      RoomSeatGridSetup.current = null;
      expect(await RoomSeatGridSetup.takeThroughCurrent(take), isFalse);
      expect(setups, 0);
      expect(attempts, 1);
    });
  });

  group('who may open the room (RoomSeatGridSetup.mayOpenRoom)', () {
    bool may({bool host = false, String me = '7', String? owner = '9', List<Object?> admins = const [], List<Object?> inRoom = const []}) =>
        RoomSeatGridSetup.mayOpenRoom(isHost: host, me: me, ownerId: owner, admins: admins, adminsInRoom: inRoom);

    test('the host, the owner by id, an admin of the room, an admin seen in the room: yes', () {
      expect(may(host: true), isTrue);
      expect(may(me: '9'), isTrue);
      expect(may(admins: [7]), isTrue);
      expect(may(inRoom: ['7']), isTrue);
    });

    test('anyone else: no (an unknown owner never matches the user)', () {
      expect(may(), isFalse);
      expect(may(owner: null), isFalse);
      expect(may(admins: [8, '10'], inRoom: [11]), isFalse);
    });
  });

  group('the real room screen', () {
    late FlutterExceptionHandler? previousOnError;

    Future<void> mount(WidgetTester tester, {required bool isHost}) async {
      await di.reset();
      di.registerFactory<RoomStateManager>(() => RoomStateManager());
      di.registerSingleton<RoomHandlerBloc>(RoomHandlerBloc(enterRoomUC: EnterRoomUC(_Repo())));
      EarlyStreamToken.resetForTest();
      EarlyStreamToken.start('55', () => Completer<StreamTokenResult>().future);
      RoomData.instance.room = EnterRoomModel(id: 55, ownerId: 9, roomName: 'Dream', roomCover: 'c.png', mode: '3');
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final previous = FlutterError.onError;
      previousOnError = previous;
      FlutterError.onError = (_) {};
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => MaterialApp(
          home: RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: isHost, isLocked: true),
        ),
      ));
      await tester.pump();
    }

    testWidgets('the screen has the grid setup, a host may use it, and it is gone with the screen', (tester) async {
      await mount(tester, isHost: true);
      final grid = RoomSeatGridSetup.current;
      expect(grid, isNotNull, reason: 'the room screen builds it when the kit hands over its controller');
      expect(grid!.canSetup(), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(minutes: 2));
      expect(RoomSeatGridSetup.current, isNull, reason: 'a closed room must not keep its setup for the next one');
      expect(await grid.force(), isFalse);
    });

    testWidgets('a guest (not the host, not the owner, not an admin) may not set the grid up', (tester) async {
      await mount(tester, isHost: false);
      expect(RoomSeatGridSetup.current, isNotNull);
      expect(RoomSeatGridSetup.current!.canSetup(), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(minutes: 2));
    });

    testWidgets('the room hands the kit error to the setup: onError no_seat_grid has a host set the grid up (saved mode 3, 9 seats, people retained)', (tester) async {
      final lines = <String>[];
      final printer = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => lines.add(message ?? '');
      await mount(tester, isHost: true);
      final room = tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom));
      expect(room.onError, isNotNull);

      room.onError!('mic_permission_denied', 'x');
      await tester.pump(const Duration(milliseconds: 100));
      final afterOtherCode = lines.where((l) => l.contains('setupSeats(')).length;

      room.onError!('no_seat_grid', 'x');
      await tester.pump(const Duration(milliseconds: 100));
      final setupLines = lines.where((l) => l.contains('count: 9, mode: free, modeId: 3, policy: retain')).length;
      final logged = lines.any((l) => l.contains('[ROOM_CONN] seat grid setup ok='));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(minutes: 2));

      debugPrint = printer;
      FlutterError.onError = previousOnError;
      expect(afterOtherCode, 0, reason: 'another code sets nothing up');
      expect(setupLines, 1, reason: 'the saved mode and its seat count, keeping the people on seats');
      expect(logged, isTrue);
    });

    testWidgets('a guest hears no_seat_grid and sets nothing up', (tester) async {
      final lines = <String>[];
      final printer = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => lines.add(message ?? '');
      await mount(tester, isHost: false);
      tester.widget<UTDAudioRoom>(find.byType(UTDAudioRoom)).onError!('no_seat_grid', 'x');
      await tester.pump(const Duration(milliseconds: 100));
      final asked = lines.where((l) => l.contains('setupSeats(')).length;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(minutes: 2));
      debugPrint = printer;
      FlutterError.onError = previousOnError;
      expect(asked, 0);
    });
  });

  test('the seat tap and the owner seat take through the setup (their adapters are private to the sheet and the controller)', () {
    String read(String p) => File(p).readAsStringSync();
    expect(read('lib/src/features/room/presentation/component/widgets/seat_options_sheet.dart'), contains('RoomSeatGridSetup.takeThroughCurrent(attempt)'));
    expect(read('lib/src/features/room/presentation/room_controller.dart'), contains('RoomSeatGridSetup.takeThroughCurrent(takeOwnerSeat)'));
    expect(read('lib/src/features/room/presentation/component/widgets/seat_options_sheet.dart'), isNot(contains('RoomSeatGridSetup.current')));
    expect(read('lib/src/features/room/presentation/room_controller.dart'), isNot(contains('RoomSeatGridSetup.current')));
  });
}
