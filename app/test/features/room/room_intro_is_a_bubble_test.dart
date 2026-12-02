import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/messages/tabbed_messages_view.dart';
import 'package:general/src/features/room/presentation/component/room_header/room_intro_bubble.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_slots.dart';
import 'package:general/src/features/room/room_strings.dart';

/// Owner, 2026-11-29: the first line of the room chat is the admin's public message (the panel's room rules), the room's intro is NOT a
/// chat line: it floats over the room rank for about ten seconds after the user comes in, and stays readable in the room data screen.
class _NoopUpdateRoom implements UpdateRoomUC {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  const screen = Size(390, 844);
  const rule = 'Be kind. No spam. The admin wrote this in the panel.';
  const intro = 'Welcome to my room, we play music every night.';

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_room_intro_bubble_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    if (!GetIt.I.isRegistered<UpdateRoomBloc>()) {
      GetIt.I.registerFactory<UpdateRoomBloc>(() => UpdateRoomBloc(_NoopUpdateRoom()));
    }
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.devicePixelRatio = 1.0;
    view.physicalSize = screen;
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  Future<void> pumpApp(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: screen,
        builder: (_, __) => MaterialApp(home: Scaffold(body: SizedBox(height: 600, child: child))),
      ),
    );
    await tester.pump();
  }

  group('the chat', () {
    testWidgets('the admin message is the first line and the intro is not in the chat', (tester) async {
      RoomData.instance.room = EnterRoomModel(roomName: 'r', roomRule: rule, roomDescription: intro);
      await pumpApp(tester, const TabbedMessagesView());
      expect(find.text(rule), findsOneWidget);
      expect(find.textContaining(intro), findsNothing);
      expect(find.textContaining(RoomStrings.roomDescription.tr()), findsNothing);
    });

    testWidgets('no admin message: no empty first line', (tester) async {
      RoomData.instance.room = EnterRoomModel(roomName: 'r', roomRule: '  ', roomDescription: intro);
      await pumpApp(tester, const TabbedMessagesView());
      expect(find.byType(Text), findsNothing);
      expect(roomChatHeadCount('  '), 0);
      expect(roomChatHeadCount(rule), 1);
    });
  });

  group('the bubble', () {
    testWidgets('shows the intro on entry and is gone after ten seconds', (tester) async {
      await pumpApp(tester, const RoomIntroBubble(text: intro));
      expect(find.text(intro), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text(intro), findsOneWidget, reason: 'still there before the ten seconds');
      await tester.pump(const Duration(seconds: 1, milliseconds: 300));
      expect(find.text(intro), findsNothing);
    });

    testWidgets('the clock starts when the text arrives, not when the header is built', (tester) async {
      await pumpApp(tester, const RoomIntroBubble(text: ''));
      await tester.pump(const Duration(seconds: 30));
      await pumpApp(tester, const RoomIntroBubble(text: intro));
      expect(find.text(intro), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      expect(find.text(intro), findsNothing);
    });

    testWidgets('a room with no intro shows nothing', (tester) async {
      await pumpApp(tester, const RoomIntroBubble(text: '   '));
      expect(find.byType(Text), findsNothing);
    });

    test('the edited intro wins over the one sent on entry', () {
      expect(roomIntroText('new', 'old'), 'new');
      expect(roomIntroText('', ' old '), 'old');
      expect(roomIntroText(null, null), '');
    });

    // The room's layers as the screen builds them: the header (the room capsule, the anchor, then the rank), the seats under it, and the foreground over all.
    Future<void> pumpRoom(WidgetTester tester, String text, {VoidCallback? onCapsuleTap}) async {
      await pumpApp(
        tester,
        Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  key: const Key('capsule'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onCapsuleTap,
                  child: Container(width: 200, height: 60, color: const Color(0xFF00FF00)),
                ),
                const RoomIntroAnchor(),
                const Row(children: [SizedBox(key: Key('rank'), width: 80, height: 24)]),
                Container(key: const Key('seats'), width: 390, height: 200, color: const Color(0xFFFF0000)),
              ],
            ),
            Positioned(left: 0, top: 0, child: RoomIntroBubble(text: text)),
          ],
        ),
      );
    }

    testWidgets('the bubble hangs ABOVE the rank and nothing moves before, while and after it shows', (tester) async {
      await pumpRoom(tester, '');
      final rankTop = tester.getTopLeft(find.byKey(const Key('rank'))).dy;
      final seatsTop = tester.getTopLeft(find.byKey(const Key('seats'))).dy;
      expect(rankTop, 60, reason: 'the bubble holds no room: the rank starts right under the capsule');

      await pumpRoom(tester, intro);
      expect(find.text(intro), findsOneWidget, reason: 'the bubble is on screen');
      final bubble = tester.getRect(find.text(intro));
      final rankBox = tester.getRect(find.byKey(const Key('rank')));
      expect(bubble.bottom, lessThanOrEqualTo(rankBox.top), reason: 'the bubble sits right above the rank, never under it');
      expect(bubble.left, greaterThanOrEqualTo(rankBox.left));
      expect(tester.getTopLeft(find.byKey(const Key('rank'))).dy, rankTop, reason: 'the rank does not move for the bubble');
      expect(tester.getTopLeft(find.byKey(const Key('seats'))).dy, seatsTop, reason: 'the seats stay put while the bubble shows');

      await tester.pump(const Duration(seconds: 11));
      expect(find.text(intro), findsNothing);
      expect(tester.getTopLeft(find.byKey(const Key('rank'))).dy, rankTop, reason: 'and after it is gone');
      expect(tester.getTopLeft(find.byKey(const Key('seats'))).dy, seatsTop);
    });

    testWidgets('the bubble is painted over what is under it, and a tap through it still reaches that', (tester) async {
      var taps = 0;
      await pumpRoom(tester, intro, onCapsuleTap: () => taps++);

      final capsuleBox = tester.getRect(find.byKey(const Key('capsule')));
      final bubbleBox = tester.getRect(find.text(intro));
      expect(capsuleBox.overlaps(bubbleBox), isTrue, reason: 'the bubble is over the header capsule it hangs from');
      final order = tester.allRenderObjects.toList();
      final capsuleAt = order.indexOf(tester.renderObject(find.byKey(const Key('capsule'))));
      final bubbleAt = order.indexOf(tester.renderObject(find.text(intro)));
      expect(bubbleAt, greaterThan(capsuleAt), reason: 'paint order: the header first, the bubble over it');

      await tester.tapAt(bubbleBox.center);
      expect(taps, 1, reason: 'the capsule under the bubble is still tappable');
      await tester.pump(const Duration(seconds: 11));
    });

    test('the real room header puts the anchor right above the rank, not under it', () {
      final src = File('lib/src/features/room/presentation/component/room_header/room_header.dart').readAsStringSync();
      final anchor = src.indexOf('const RoomIntroAnchor()');
      final rank = src.indexOf('RankWidget(roomEntity');
      expect(anchor, greaterThan(0), reason: 'the header carries the anchor');
      expect(rank, greaterThan(0));
      expect(anchor, lessThan(rank), reason: 'the owner: the intro bubble is above the room rank');
    });

    testWidgets('leaving the room before the ten seconds cancels the clock', (tester) async {
      await pumpApp(tester, const RoomIntroBubble(text: intro));
      await tester.pump(const Duration(seconds: 3));
      await pumpApp(tester, const SizedBox());
      // a timer left running fails the test when it ends
    });
  });

  testWidgets('the room data screen shows the intro', (tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: SettingScreen(roomData: EnterRoomModel(id: 5, ownerId: 77, roomName: 'n', roomDescription: intro, uidOwnerRoom: '4608519')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(intro), findsOneWidget);
  });
}
