// The owner's own entry draws from local data: the entrance effect and their face on seat 0 come up with the screen, without the engine being
// connected, the join messages going out or takeSeat answering. A visitor is untouched.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_entry_effect.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/owner_join_local.dart';
import 'package:general/src/features/room/presentation/room_controller.dart' show RoomData;

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('owner_join_local_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    MyDataModel.fromJson({
      'id': 2,
      'name': 'Owner',
      'change_room_effect': {'show_entrance': true},
    });
  });

  tearDown(() {
    OwnerJoinLocal.end();
    UserEntryEffect.clear();
    const MyDataModel().clearInstance();
  });

  group('the entrance', () {
    testWidgets('the owner plays it on the first frame, not connected', (tester) async {
      final played = <Map<String, dynamic>>[];
      UserEntryEffect.provide(played.add);

      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      expect(played, isEmpty, reason: 'not while the screen is still being built');
      await tester.pump();

      expect(played, hasLength(1));
      expect(played.single['messageContent']['userId'], '2');
      expect(OwnerJoinLocal.takePlayed(), isTrue);
      expect(OwnerJoinLocal.takePlayed(), isFalse, reason: 'once per entry');
    });

    testWidgets('a visitor is not touched', (tester) async {
      final played = <Map<String, dynamic>>[];
      UserEntryEffect.provide(played.add);

      OwnerJoinLocal.begin(isOwner: false, restoring: false);
      await tester.pump();

      expect(played, isEmpty);
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
      expect(OwnerJoinLocal.takePlayed(), isFalse);
    });

    testWidgets('a restore from minimize plays nothing', (tester) async {
      final played = <Map<String, dynamic>>[];
      UserEntryEffect.provide(played.add);

      OwnerJoinLocal.begin(isOwner: true, restoring: true);
      await tester.pump();

      expect(played, isEmpty);
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });

    testWidgets('leaving before the first frame plays nothing', (tester) async {
      final played = <Map<String, dynamic>>[];
      UserEntryEffect.provide(played.add);

      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      OwnerJoinLocal.end();
      await tester.pump();

      expect(played, isEmpty);
    });

    testWidgets('leaving the room ends the placeholder', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      expect(OwnerJoinLocal.pendingSeat.value, isTrue);
      OwnerJoinLocal.end();
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });
  });

  group('who is the owner', () {
    test('the signed-in user owns the room they are in, or not', () {
      RoomData.instance.room = EnterRoomModel(id: 5, ownerId: 2);
      expect(OwnerJoinLocal.isOwner(), isTrue);
      RoomData.instance.room = EnterRoomModel(id: 5, ownerId: 9);
      expect(OwnerJoinLocal.isOwner(), isFalse);
    });
  });

  group('the seat answer', () {
    testWidgets('a refused take clears the placeholder at once', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      expect(await OwnerJoinLocal.takeSeat(() async => false), isFalse);
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });

    testWidgets('a failed take clears the placeholder and still throws', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      await expectLater(OwnerJoinLocal.takeSeat(() async => throw TimeoutException('slow')), throwsA(isA<TimeoutException>()));
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });

    testWidgets('an accepted take with no seat state keeps the owner until the short window ends', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      expect(await OwnerJoinLocal.takeSeat(() async => true), isTrue);
      expect(OwnerJoinLocal.pendingSeat.value, isTrue, reason: 'no blink between the answer and the seat update');

      await tester.pump(OwnerJoinLocal.settleWindow - const Duration(milliseconds: 100));
      expect(OwnerJoinLocal.pendingSeat.value, isTrue);

      await tester.pump(const Duration(milliseconds: 200));
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });

    testWidgets('the kit drawing the owner ends it sooner; someone else does not', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      await OwnerJoinLocal.takeSeat(() async => true);

      OwnerJoinLocal.seatSeen('99');
      await tester.pump();
      expect(OwnerJoinLocal.pendingSeat.value, isTrue);

      OwnerJoinLocal.seatSeen('2');
      await tester.pump();
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
      await tester.pump(OwnerJoinLocal.settleWindow);
    });

    testWidgets('leaving while the take is in flight leaves nothing pending', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      final answer = OwnerJoinLocal.takeSeat(() async => true);
      OwnerJoinLocal.end();
      await answer;
      await tester.pump(OwnerJoinLocal.settleWindow);
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });

    testWidgets('a failed connection clears the placeholder', (tester) async {
      OwnerJoinLocal.begin(isOwner: true, restoring: false);
      expect(OwnerJoinLocal.pendingSeat.value, isTrue);
      OwnerJoinLocal.connectFailed();
      expect(OwnerJoinLocal.pendingSeat.value, isFalse);
    });
  });

  group('seat 0', () {
    Future<void> pump(WidgetTester tester, int index, ValueNotifier<bool> pending) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final previous = FlutterError.onError;
      FlutterError.onError = (_) {};
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: OwnerSeatPlaceholder(
                index: index,
                size: 64,
                attributes: const {'name': 'Zed'},
                pending: pending,
                fallback: () => const SizedBox(key: Key('empty-seat')),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
    }

    testWidgets('shows the owner from local data while the seat is pending', (tester) async {
      await pump(tester, 0, ValueNotifier(true));
      expect(find.byType(SeatAvatarWidget), findsOneWidget);
      expect(find.byKey(const Key('empty-seat')), findsNothing);
      expect(find.text('Zed'), findsWidgets);
    });

    testWidgets('goes back to the empty seat once it is no longer pending', (tester) async {
      final pending = ValueNotifier(true);
      await pump(tester, 0, pending);
      pending.value = false;
      await tester.pump();
      expect(find.byType(SeatAvatarWidget), findsNothing);
      expect(find.byKey(const Key('empty-seat')), findsOneWidget);
    });

    testWidgets('only seat 0 is the owner\'s', (tester) async {
      await pump(tester, 3, ValueNotifier(true));
      expect(find.byType(SeatAvatarWidget), findsNothing);
      expect(find.byKey(const Key('empty-seat')), findsOneWidget);
    });
  });

  group('the wiring', () {
    // Whitespace-insensitive: only the code's shape is pinned, not its layout.
    String read(String path) => File(path).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
    final screen = read('lib/src/features/room/presentation/room_screen.dart');
    final controller = read('lib/src/features/room/presentation/room_controller.dart');

    test('the screen starts it, for a restore only when still connected', () {
      expect(
        screen.contains('OwnerJoinLocal.begin( isOwner: widget.ownerId == MyDataModel.getInstance().id?.toString(), '
            'restoring: RoomData.instance.utdController?.isConnected ?? false, );'),
        isTrue,
      );
      expect(screen.contains('OwnerJoinLocal.end();'), isTrue);
    });

    test('seat 0 is drawn by the placeholder', () {
      expect(screen.contains('emptySeatBuilder: (index, size) => OwnerSeatPlaceholder('), isTrue);
      expect(screen.contains('fallback: () => EmptySeat(index: index, size: size),'), isTrue);
      expect(screen.contains('OwnerJoinLocal.seatSeen(userId);'), isTrue);
    });

    test('a failed connection stops it', () {
      final at = screen.indexOf('onConnectError: (error, stackTrace) async {');
      expect(at, greaterThan(0));
      expect(screen.substring(at, at + 400).contains('OwnerJoinLocal.connectFailed();'), isTrue);
    });

    test('only the owner takes seat 0 on entry, and through the helper', () {
      expect(controller.contains('if (OwnerJoinLocal.isOwner()) unawaited(_takeOwnerSeat());'), isTrue);
      expect(controller.contains('await OwnerJoinLocal.takeSeatThenMic('), isTrue);
    });
  });

  test('the controller no longer holds the owner seat behind the second', () {
    final src = File('lib/src/features/room/presentation/room_controller.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final body = src.substring(src.indexOf('void onEnterRoomSuccess()'), src.indexOf('Future<void> _takeOwnerSeat()'));
    final beforeDelay = body.substring(0, body.indexOf('Future.delayed'));
    expect(beforeDelay.contains('_takeOwnerSeat()'), isTrue);
  });
}
