import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/components/web_view/web_view_bridge.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/room_games_button.dart';
import 'package:general/src/features/room/room_open_games_from_web.dart';

/// A page in a web view (the game welfare event) says `open_games:room`: the page closes first, then the games open where the user is.
void main() {
  const ownBase = 'https://api.example.com/api';
  const ownPage = 'https://api.example.com/events/1';
  const nonce = 'n0nce';
  late List<String> log;
  late List<String> routes;

  void roomStage({required bool inRoom, bool minimized = false, bool onStage = true}) {
    Places.register(
      'room.stage',
      PlaceEntry(id: 'stage', feature: 'voice_rooms', data: {
        'inRoom': () => inRoom,
        'minimized': () => minimized,
        'onStageRoute': () => onStage,
        'popToRoom': (BuildContext c) => log.add('popToRoom'),
      }),
    );
    Places.register(
      'room.reopen',
      PlaceEntry(id: 'reopen', feature: 'voice_rooms', data: {
        'call': (Map<String, Object?> a) async {
          log.add('reopen');
          return <String, Object?>{};
        },
      }),
    );
  }

  void picker() => Places.register(
        roomGamesPickerPlace,
        PlaceEntry(id: 'games', feature: 'games', data: {
          'call': (Map<String, Object?> a) async {
            log.add('picker:${a['context'] is BuildContext}');
            return <String, Object?>{'opened': true};
          },
        }),
      );

  setUp(() {
    log = [];
    routes = [];
    Places.clear();
    WebViewBridge.clearCommands();
    AppFeatures.reset();
    WebViewBridge.command(openGamesWebPrefix, openGamesFromWeb, closesPage: true);
    picker();
  });

  tearDown(() {
    Places.clear();
    WebViewBridge.clearCommands();
    AppFeatures.reset();
  });

  Future<void> mount(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        navigatorKey: navKey,
        home: const SizedBox(),
        onGenerateRoute: (settings) {
          routes.add(settings.name ?? '');
          return MaterialPageRoute(settings: settings, builder: (_) => const Text('page'));
        },
      ));

  bool send(String message, {Future<void> Function()? leaving}) => WebViewBridge.handleAppMessage(
        '$nonce|$message',
        nonce: nonce,
        pageUrl: ownPage,
        baseUrl: ownBase,
        openProfile: (_) {},
        closePage: () {
          log.add('closePage');
          return leaving?.call();
        },
      );

  testWidgets('in a room: the page closes first, then the list of games opens over that room', (tester) async {
    roomStage(inRoom: true);
    await mount(tester);
    expect(send('open_games:room'), isTrue);
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'picker:true']);
  });

  testWidgets('in a room that is minimized: the room comes back first', (tester) async {
    roomStage(inRoom: true, minimized: true);
    await mount(tester);
    send('open_games:room');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'reopen', 'picker:true']);
  });

  testWidgets('in a room but on another page: back to the room first', (tester) async {
    roomStage(inRoom: true, onStage: false);
    await mount(tester);
    send('open_games:room');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'popToRoom', 'picker:true']);
  });

  testWidgets('in no room: the page closes and the list of games opens over the screen it was on, with no room brought back', (tester) async {
    roomStage(inRoom: false);
    await mount(tester);
    expect(send('open_games:room'), isTrue);
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'picker:true']);
  });

  testWidgets('nobody answers the games place (UTD Games is off): the page closes and nothing else happens, without a crash', (tester) async {
    roomStage(inRoom: false);
    Places.clearPlace(roomGamesPickerPlace);
    await mount(tester);
    send('open_games:room');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage']);
    expect(tester.takeException(), isNull);
  });

  test('the room module installs the command', () {
    final src = File('lib/src/features/room/room_module.dart').readAsStringSync();
    expect(src, contains('WebViewBridge.command(openGamesWebPrefix, openGamesFromWeb, closesPage: true);'));
  });

  testWidgets('a double tap: the page closes once and the games open once', (tester) async {
    roomStage(inRoom: true);
    await mount(tester);
    expect(send('open_games:room'), isTrue);
    expect(send('open_games:room'), isFalse, reason: 'the second message is ignored whole while the first is running');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'picker:true']);
  });

  testWidgets('after it finished, the page may ask again', (tester) async {
    roomStage(inRoom: true);
    await mount(tester);
    send('open_games:room');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    send('open_games:room');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'picker:true', 'closePage', 'picker:true']);
  });

  testWidgets('the games open only after the page has finished leaving, not after a fixed time', (tester) async {
    roomStage(inRoom: true);
    await mount(tester);
    final leaving = Completer<void>();
    send('open_games:room', leaving: () => leaving.future);
    await tester.pump(const Duration(seconds: 5));
    expect(log, ['closePage'], reason: 'the page is still on its way out');
    leaving.complete();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['closePage', 'picker:true']);
  });

  testWidgets('run called directly twice while the closing handler runs: the second is refused', (tester) async {
    roomStage(inRoom: true);
    // The bridge's idle 'page closed' future is made inside this test's zone, so the handler's await on it is driven by pump.
    WebViewBridge.clearCommands();
    WebViewBridge.command(openGamesWebPrefix, openGamesFromWeb, closesPage: true);
    await mount(tester);
    expect(WebViewBridge.run('open_games:room', pageUrl: ownPage, baseUrl: ownBase), isTrue);
    expect(WebViewBridge.run('open_games:room', pageUrl: ownPage, baseUrl: ownBase), isFalse);
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log, ['picker:true']);
    expect(WebViewBridge.run('open_games:room', pageUrl: ownPage, baseUrl: ownBase), isTrue, reason: 'after it finished it may run again');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
  });

  testWidgets('another argument does nothing (the page still closes, as the page asked for the games)', (tester) async {
    roomStage(inRoom: true);
    await mount(tester);
    send('open_games:lobby');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(log.where((l) => l.startsWith('picker')), isEmpty);
  });

  testWidgets('an untrusted page cannot ask: nothing closes, nothing opens', (tester) async {
    roomStage(inRoom: true);
    await mount(tester);
    final ran = WebViewBridge.handleAppMessage(
      '$nonce|open_games:room',
      nonce: nonce,
      pageUrl: 'https://evil.example.org/x',
      baseUrl: ownBase,
      openProfile: (_) {},
      closePage: () => log.add('closePage'),
    );
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(ran, isFalse);
    expect(log, isEmpty);
  });

  testWidgets('the page may let the message through to the app', (tester) async {
    expect(WebViewBridge.jsCondition('m'), contains("m.startsWith('open_games:')"));
  });

  testWidgets('a command that closes the page: the page is closed before its handler runs', (tester) async {
    WebViewBridge.command('open_y:', (_) => log.add('y'), closesPage: true);
    send('open_y:1');
    expect(log, ['closePage', 'y']);
  });

  testWidgets('a command that does not close the page leaves it open', (tester) async {
    WebViewBridge.command('open_x:', (_) => log.add('x'));
    send('open_x:1');
    expect(log, ['x']);
  });
}
