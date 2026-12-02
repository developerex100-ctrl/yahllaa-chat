import 'package:general/src/features/room/room_strings.dart';
import 'package:general/src/features/live/engine/live_scene.dart';
import 'package:general/src/features/live/live_strings.dart';
import 'package:general/src/features/games/games_strings.dart';
import 'package:general/src/features/live/engine/live_scene.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/live/presentation/component/messages/live_tabbed_messages_view.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';
import 'package:general/src/features/room/engine/chat_top_fade_mask.dart';
import 'package:general/src/features/room/engine/room_chat_tabs.dart';
import 'package:general/src/features/live/engine/chat_top_fade_mask.dart' as lc_mask;
import 'package:general/src/features/live/engine/live_chat_tabs.dart' as lc_tabs;
import 'package:general/src/features/room/presentation/component/messages/tabbed_messages_view.dart';
import 'package:general/src/features/room/room.dart';

/// The in-room chat (audio and live) is one plain list, the
/// All / Chat / Games / Gift row is behind [kRoomChatTabs], and the oldest
/// message at the top edge melts away.
void main() {
  late Directory tmp;
  const screen = Size(390, 844);

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_room_chat_no_tabs_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    LiveRoomData.instance.reset();
    RoomData.instance.room = EnterRoomModel(roomName: 'r');
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.devicePixelRatio = 1.0;
    view.physicalSize = screen;
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  Future<void> pumpChat(WidgetTester tester, Widget chat) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: screen,
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: SizedBox(height: 600, child: chat)),
        ),
      ),
    );
    await tester.pump();
  }

  List<String> tabTitles() => [
        StringManager.all.tr(),
        RoomStrings.chatTab.tr(),
        GamesStrings.games.tr(),
        LiveStrings.gift.tr(),
      ];

  test('the setting ships off', () {
    expect(RoomChatTabs.defaultEnabled, isFalse);
    expect(RoomChatTabs.enabled.value, isFalse);
  });

  testWidgets('the owner turning the setting on shows the tabs live, off hides',
      (tester) async {
    addTearDown(() => lc_tabs.LiveChatTabs.enabled.value = false);
    await pumpChat(tester, const LiveTabbedMessagesView(isHostOverride: false));
    expect(find.text(StringManager.all.tr()), findsNothing);
    lc_tabs.LiveChatTabs.enabled.value = true;
    await tester.pump();
    for (final t in tabTitles()) {
      expect(find.text(t), t == GamesStrings.games.tr() ? findsNothing : findsOneWidget,
          reason: 'the live games tab needs a feature that draws games');
    }
    lc_tabs.LiveChatTabs.enabled.value = false;
    await tester.pump();
    expect(find.text(StringManager.all.tr()), findsNothing);
  });

  test('a room is built with the setting off and keeps it through a merge', () {
    final room = EnterRoomModel(roomName: 'r');
    expect(room.chatTabsEnabled, isFalse);
    room.copyWith(roomName: 'x');
    expect(room.chatTabsEnabled, isFalse);
    room.copyWith(chatTabsEnabled: true);
    expect(room.chatTabsEnabled, isTrue);
    room.copyWith(roomName: 'y');
    expect(room.chatTabsEnabled, isTrue, reason: 'a partial update keeps it');
  });

  testWidgets('audio room: no tab row, the list sits behind a fade mask',
      (tester) async {
    await pumpChat(tester, const TabbedMessagesView());
    for (final t in tabTitles()) {
      expect(find.text(t), findsNothing, reason: '"$t" tab must be gone');
    }
    expect(
      find.descendant(
        of: find.byType(ChatTopFadeMask),
        matching: find.byType(ShaderMask),
      ),
      findsOneWidget,
    );
    expect(find.byType(ListView), findsOneWidget);
  });

  testWidgets('audio room: the flag brings the tabs back', (tester) async {
    await pumpChat(tester, const TabbedMessagesView(showTabs: true));
    for (final t in tabTitles()) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('live room: no tab row, enlarge button stays, fade mask present',
      (tester) async {
    await pumpChat(tester, const LiveTabbedMessagesView(isHostOverride: false));
    for (final t in tabTitles()) {
      expect(find.text(t), findsNothing, reason: '"$t" tab must be gone');
    }
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(lc_mask.ChatTopFadeMask),
        matching: find.byType(ShaderMask),
      ),
      findsOneWidget,
    );
  });

  testWidgets('live room: the flag brings the tabs back', (tester) async {
    await pumpChat(
      tester,
      const LiveTabbedMessagesView(isHostOverride: false, showTabs: true),
    );
    for (final t in tabTitles()) {
      expect(find.text(t), t == GamesStrings.games.tr() ? findsNothing : findsOneWidget,
          reason: 'no games feature, no games tab');
    }
  });

  testWidgets('live room: a feature that draws games brings the games tab',
      (tester) async {
    liveChatLines.register(LiveChatLine(
      id: 'game.Dice',
      builder: (_, __, ___) => const SizedBox.shrink(),
    ));
    addTearDown(liveChatLines.clear);
    await pumpChat(
      tester,
      const LiveTabbedMessagesView(isHostOverride: false, showTabs: true),
    );
    for (final t in tabTitles()) {
      expect(find.text(t), findsOneWidget);
    }
  });

  test('the fade only starts once something is above the edge', () {
    expect(chatTopFadeStrength(0, kChatTopFadeHeight), 0);
    expect(chatTopFadeStrength(kChatTopFadeHeight / 2, kChatTopFadeHeight), 0.5);
    expect(chatTopFadeStrength(5000, kChatTopFadeHeight), 1);
    final fresh = chatTopFadeGradient(0, 0.2);
    final scrolled = chatTopFadeGradient(1, 0.2);
    expect(fresh.colors.first.a, 1.0, reason: 'nothing above: no fade');
    expect(scrolled.colors.first.a, 0.0, reason: 'scrolled: edge fully faded');
    expect(scrolled.colors.last.a, 1.0, reason: 'the rest stays readable');
  });

  testWidgets('the mask repaints with the scroll position', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          height: 300,
          child: ChatTopFadeMask(
            controller: controller,
            child: ListView.builder(
              controller: controller,
              itemCount: 40,
              itemBuilder: (_, i) => SizedBox(height: 40, child: Text('m$i')),
            ),
          ),
        ),
      ),
    );
    final before = tester.widget<ShaderMask>(find.byType(ShaderMask));
    controller.jumpTo(200);
    await tester.pump();
    final after = tester.widget<ShaderMask>(find.byType(ShaderMask));
    expect(identical(before.shaderCallback, after.shaderCallback), isFalse);
  });
}
