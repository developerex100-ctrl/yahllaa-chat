// The room's interactions (dice, rock-paper-scissors, lucky number) are part of the room, not an add-on: the launcher is a bottom-bar button of the
// room and a button of the broadcast's bar, it sends through the channel of whichever room the viewer is in, and its name is a translation key.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/interactions/room_interactions_button.dart';
import 'package:general/src/features/room/interactions/room_interactions_register.dart';
import 'package:general/src/features/room/interactions/room_interactions_strings.dart';
import 'package:general/src/features/room/interactions/results/dice_result_body.dart';
import 'package:general/src/features/room/interactions/results/rps_result_body.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:get_it/get_it.dart';

class _Channel implements RoomChannel {
  final sent = <(String, Map<String, dynamic>?)>[];
  @override
  void sendChat(String message, {Map<String, dynamic>? userData}) => sent.add((message, userData));
  @override
  void showSystemLine(String text) {}
  @override
  void sendRoomData(Map<String, dynamic> data) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Places.clear();
    roomChatLines.clear();
    MyDataModel.fromJson({'id': 42});
  });
  tearDown(() {
    Places.clear();
    roomChatLines.clear();
    RoomChannels.provide(RoomChannels.none);
    MyDataModel.getInstance().clearInstance();
  });

  test('the launcher is a bottom-bar button of the room, under the voice rooms feature', () {
    registerRoomInteractions();
    final entry = roomBarButtonSlot.visible().where((e) => e.id == 'room_interactions').toList();
    expect(entry, hasLength(1));
    expect(entry.single.feature, 'voice_rooms');
  });

  test('the room module itself registers the interactions (no module of their own)', () {
    RoomModule().registerDependencies(GetIt.asNewInstance());
    expect(roomBarButtonSlot.visible().map((e) => e.id), contains('room_interactions'));
    expect(Places.entries('live.control_buttons').map((e) => e.id), contains('room_interactions'));
    expect(roomChatLines.visible().map((l) => l.id), contains('game.Dice'));
  });

  test('the broadcast bar reads the same launcher by key', () {
    registerRoomInteractions();
    final entries = Places.entries('live.control_buttons');
    expect(entries.map((e) => e.id), ['room_interactions']);
    expect(entries.single.feature, 'voice_rooms');
    expect(entries.single.get<Widget Function(BuildContext)>('builder'), isNotNull);
  });

  test('the broadcast bar draws the buttons of that place in the viewer row only (the stage row has no room: it is an item of the (...) sheet)', () {
    final src = File('lib/src/features/live/presentation/widgets/live_controls_bar.dart').readAsStringSync();
    expect(RegExp(r'\.\.\._placeButtons\(context\)').allMatches(src).length, 1);
    expect(src.contains('liveControlButtonsPlace'), isTrue);
  });

  test('its name is a translation key, not a text in the code', () {
    expect(RoomInteractionsStrings.titleKey, 'voice_rooms.interactions.title');
    final src = File('lib/src/features/room/interactions/room_interactions_button.dart').readAsStringSync();
    expect(src.contains('RoomInteractionsStrings.titleKey.tr()'), isTrue);
  });

  test('the rock-paper-scissors tile is named by a real key, not the bare "rps" the server has no text for', () {
    expect(RoomInteractionsStrings.rpsKey, isNot(equalsIgnoringCase('rps')));
    expect(RoomInteractionsStrings.rpsKey, 'Rock Paper Scissors');
    final src = File('lib/src/features/room/interactions/room_interactions_strings.dart').readAsStringSync();
    expect(src.contains('differentCommentKey'), isFalse);
  });

  for (final game in [
    ('dice', (Key k) => DiceResultBody(key: k, randomNum: 2)),
    ('rps', (Key k) => RockPaperScissorsResultBody(key: k, randomNum: 1)),
  ]) {
    testWidgets("the ${game.$1} result is not a spinner while the games cache is empty", (tester) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: game.$2(ValueKey('k_${game.$1}')))),
      ));
      await tester.pump();
      expect(find.byType(AppLoading), findsNothing);
      expect(find.byType(Image), findsOneWidget, reason: 'the picture shipped with the app stands in');
      await tester.pump(const Duration(seconds: 4));
    });
  }

  testWidgets('tapping the launcher then a game sends it through the channel of the room the viewer is in', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final channel = _Channel();
    RoomChannels.provide(channel);
    registerRoomInteractions();
    final build = Places.entries('live.control_buttons').single.get<Widget Function(BuildContext)>('builder')!;

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Builder(builder: build))),
    ));
    expect(find.bySemanticsLabel(RoomInteractionsStrings.titleKey), findsOneWidget);

    await tester.tap(find.byType(GestureDetector).first);
    await tester.pumpAndSettle();
    final tiles = find.byType(GestureDetector);
    expect(tiles, findsWidgets);
    await tester.tap(tiles.last);
    await tester.pumpAndSettle();

    expect(channel.sent, hasLength(1));
    expect(channel.sent.single.$2?['type'], 'games');
    expect(channel.sent.single.$2?['gameType'], isNotNull);
  });

  testWidgets('the (...) sheet item closes the sheet first, and only then opens the launcher over the broadcast screen', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final events = <String>[];
    final observer = _Observer(events);
    late BuildContext screen;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        navigatorObservers: [observer],
        home: Scaffold(body: Builder(builder: (c) {
          screen = c;
          return const SizedBox();
        })),
      ),
    ));
    // the (...) sheet, with the item in it, opened over the broadcast screen
    showModalBottomSheet<void>(
      context: screen,
      builder: (sheet) => RoomInteractionsSheetItem(closeSheet: () => Navigator.pop(sheet), rootContext: screen),
    );
    await tester.pumpAndSettle();
    events.clear();

    await tester.tap(find.byType(RoomInteractionsSheetItem));
    await tester.pumpAndSettle();

    expect(events, ['pop the sheet', 'push the launcher'], reason: 'the sheet closes first, then the launcher opens');
    expect(find.byType(RoomInteractionsSheetItem), findsNothing, reason: 'the sheet is gone');
    expect(find.text('Lucky Number'), findsOneWidget, reason: 'the tiles of the launcher are on the screen');
  });
}

class _Observer extends NavigatorObserver {
  _Observer(this.events);
  final List<String> events;
  bool _launcher = false;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is ModalBottomSheetRoute) events.add('pop the sheet');
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // the launcher is the second sheet-like route pushed after the item was tapped
    if (route is! PageRoute && !_launcher && events.isNotEmpty && events.last == 'pop the sheet') {
      _launcher = true;
      events.add('push the launcher');
    } else if (route is! PageRoute && events.isEmpty) {
      events.add('push (before the sheet closed)');
    }
  }
}
