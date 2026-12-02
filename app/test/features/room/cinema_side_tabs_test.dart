import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/room_chat_tabs.dart';
import 'package:general/src/features/room/presentation/component/messages/tabbed_messages_view.dart';
import 'package:general/src/features/room/room.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' as audio;
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room_cinema/room_cinema_places.dart';

/// The owner's one switch (the room's comments tabs) in a cinema room: on, All / Chat / Gifts stand beside the list as the kit's vertical
/// tabs; off, it is one list with no tabs. A room that is not a cinema keeps the flat row.
void main() {
  late Directory tmp;
  const screen = Size(390, 844);

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_cinema_side_tabs_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    RoomData.instance.room = EnterRoomModel(roomName: 'r');
    RoomChatTabs.enabled.value = false;
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.devicePixelRatio = 1.0;
    view.physicalSize = screen;
  });

  tearDown(() {
    RoomChatTabs.enabled.value = false;
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: screen,
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: SizedBox(height: 600, child: child)),
        ),
      ),
    );
    await tester.pump();
  }

  Finder tab(String name) => find.byKey(Key('cinema_side_tab_$name'));

  String artOf(WidgetTester tester, String name) {
    final box = tester.widget<Container>(
      find.descendant(of: tab(name), matching: find.byType(Container)).first,
    );
    return ((box.decoration as BoxDecoration).image!.image as AssetImage).assetName;
  }

  group('the chat panel of the hall (states A, B and C of the design)', () {
    setUp(() => roomChatFrameSlot.register(roomCinemaChatFrame));

    tearDown(() => roomChatFrameSlot.clear());

    Rect panel(WidgetTester tester) => tester.getRect(find.byKey(const ValueKey('cinema_chat_frame')));

    testWidgets('A: tabs on, All selected: the tabs stand at the start edge and the panel takes what is left', (tester) async {
      RoomChatTabs.enabled.value = true;
      await pump(tester, const TabbedMessagesView(cinema: true));
      final p = panel(tester);
      final tabsRect = tester.getRect(tab('all'));
      expect(tabsRect.left, closeTo(8, 0.5), reason: 'the tabs are 8 in from the edge');
      expect(p.left, greaterThanOrEqualTo(tabsRect.right + 6), reason: 'the panel starts after the tabs');
      expect(p.right, closeTo(screen.width - 8, 0.5), reason: 'and reaches the other edge, 8 in');
      expect(artOf(tester, 'all'), RoomAssets.cinemaSideTabOn);
    });

    testWidgets('B: the Gifts tab is the one on, the panel is the same', (tester) async {
      RoomChatTabs.enabled.value = true;
      await pump(tester, const TabbedMessagesView(cinema: true));
      final before = panel(tester);
      await tester.tap(tab('gifts'));
      await tester.pump();
      expect(artOf(tester, 'gifts'), RoomAssets.cinemaSideTabOn);
      expect(panel(tester), before);
    });

    testWidgets('C: tabs closed: the panel takes the whole width, 12 in on each side (it was 70% of the screen)', (tester) async {
      await pump(tester, const TabbedMessagesView(cinema: true));
      final p = panel(tester);
      expect(p.left, closeTo(12, 0.5));
      expect(p.right, closeTo(screen.width - 12, 0.5));
      expect(tab('all'), findsNothing);
    });
  });

  testWidgets('tabs off (the default): one list, no tabs', (tester) async {
    await pump(tester, const TabbedMessagesView(cinema: true));
    for (final name in ['all', 'chats', 'gifts']) {
      expect(tab(name), findsNothing);
    }
  });

  testWidgets('the owner turning the switch on draws the three vertical tabs at once, All on', (tester) async {
    await pump(tester, const TabbedMessagesView(cinema: true));
    RoomChatTabs.enabled.value = true;
    await tester.pump();
    expect(tab('all'), findsOneWidget);
    expect(tab('chats'), findsOneWidget);
    expect(tab('gifts'), findsOneWidget);
    expect(tab('games'), findsNothing);
    expect(artOf(tester, 'all'), RoomAssets.cinemaSideTabOn);
    expect(artOf(tester, 'chats'), RoomAssets.cinemaSideTabOff);

    RoomChatTabs.enabled.value = false;
    await tester.pump();
    expect(tab('all'), findsNothing, reason: 'switched off again: the split is gone');
  });

  testWidgets('tapping a side tab turns it on', (tester) async {
    RoomChatTabs.enabled.value = true;
    await pump(tester, const TabbedMessagesView(cinema: true));
    await tester.tap(tab('gifts'));
    await tester.pump();
    expect(artOf(tester, 'gifts'), RoomAssets.cinemaSideTabOn);
    expect(artOf(tester, 'all'), RoomAssets.cinemaSideTabOff);
  });

  testWidgets('a room that is not a cinema never draws the vertical tabs', (tester) async {
    RoomChatTabs.enabled.value = true;
    await pump(tester, const TabbedMessagesView(cinema: false));
    expect(tab('all'), findsNothing);
    expect(find.text(StringManager.all.tr()), findsOneWidget, reason: 'the flat row is still there');
  });

  group('the tabs filter the chat for real and read right to left', () {
    audio.UTDChatMessage msg(String id, String text, [Map<String, dynamic> data = const {}]) => audio.UTDChatMessage(
          senderUserId: '5',
          senderName: 'x',
          text: text,
          timestamp: DateTime(2026),
          messageID: id,
          userData: data,
        );

    Future<_FakeRoom> room(WidgetTester tester, {bool rtl = false}) async {
      final fake = _FakeRoom([
        msg('m1', 'hello'),
        msg('m2', 'Send a gift'),
        msg('m3', 'again', {'giftName': 'rose'}),
        msg('m4', 'bye'),
      ]);
      RoomData.instance.utdController = fake;
      addTearDown(() => RoomData.instance.utdController = null);
      RoomChatTabs.enabled.value = true;
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: screen,
          builder: (_, __) => MaterialApp(
            builder: (ctx, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
            home: const Scaffold(body: SizedBox(height: 600, child: TabbedMessagesView(cinema: true))),
          ),
        ),
      );
      await tester.pump();
      return fake;
    }

    int rows(WidgetTester tester) {
      final delegate = tester.widget<ListView>(find.byType(ListView)).childrenDelegate as SliverChildBuilderDelegate;
      return delegate.estimatedChildCount! - 2; // the rule and the description come first
    }

    testWidgets('All shows every line, Gifts only the gift lines, Chat the rest', (tester) async {
      await room(tester);
      expect(rows(tester), 4);

      await tester.tap(tab('gifts'));
      await tester.pump();
      expect(rows(tester), 2, reason: 'only the two gift lines');

      await tester.tap(tab('chats'));
      await tester.pump();
      expect(rows(tester), 2, reason: 'the two plain lines');

      await tester.tap(tab('all'));
      await tester.pump();
      expect(rows(tester), 4);
    });

    for (final rtl in [false, true]) {
      testWidgets('the strip stands at the start of the row and its art follows the direction (${rtl ? 'rtl' : 'ltr'})', (tester) async {
        await room(tester, rtl: rtl);
        final x = tester.getCenter(tab('all')).dx;
        expect(rtl ? x > screen.width / 2 : x < screen.width / 2, isTrue, reason: 'x=$x');
        final box = tester.widget<Container>(find.descendant(of: tab('all'), matching: find.byType(Container)).first);
        expect(((box.decoration as BoxDecoration).image!).matchTextDirection, isTrue);
        final tabs = ['all', 'chats', 'gifts'].map((n) => tester.getTopLeft(tab(n)).dy).toList();
        expect(tabs, [...tabs]..sort(), reason: 'All, Chat, Gifts from the top down in both directions');
        expect(tester.takeException(), isNull);
      });
    }
  });
}

class _FakeChat implements audio.UTDChatController {
  _FakeChat(List<audio.UTDChatMessage> lines) : messages = ValueNotifier(lines);

  @override
  final ValueNotifier<List<audio.UTDChatMessage>> messages;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRoom implements audio.UTDRoomController {
  _FakeRoom(List<audio.UTDChatMessage> lines) : chat = _FakeChat(lines);

  final _FakeChat chat;

  @override
  audio.UTDChatController get chatController => chat;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
