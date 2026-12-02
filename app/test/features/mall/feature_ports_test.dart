import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/mall/test_mall_bag_param.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/mall/look_preview.dart';
import 'package:general/src/core/base/parameters.dart';
import 'package:general/src/core/realtime/realtime_event_handlers.dart';

/// AG-11 cut ports: reaching the chat, games, a look preview and the
/// outside-room realtime events without importing the feature behind them.
class _Chat {
  final opened = <String>[];
  final unread = ValueNotifier<int>(3);

  PlaceEntry get entry => PlaceEntry(id: 'chats', data: {
        'openConversation': (BuildContext context, MessagesParameter params) async {
          opened.add('dm:${params.userId}');
        },
        'openInbox': (BuildContext context, bool fromRoom) async {
          opened.add('inbox:$fromRoom');
        },
        'unreadCount': unread,
      });
}

class _Games {
  final launched = <Map<String, Object?>>[];

  PlaceEntry get entry => PlaceEntry(id: 'games_utd', data: {
        'call': (Map<String, Object?> args) async {
          launched.add(args);
          return <String, Object?>{};
        },
      });
}

class _Ctx extends Fake implements BuildContext {}

void main() {
  tearDown(() {
    AppFeatures.reset();
    Places.clear();
    realtimeEventHandlers.clear();
  });

  group('chats.open', () {
    test('without chats: nobody fills it, so the buttons are not drawn', () {
      expect(Places.entries('chats.open'), isEmpty);
    });

    test('the chat feature opens the conversation and the inbox', () async {
      final chat = _Chat();
      Places.register('chats.open', chat.entry);
      final entry = Places.entry('chats.open', 'chats')!;
      await entry.get<Future<void> Function(BuildContext, MessagesParameter)>(
          'openConversation')!(
          _Ctx(), const MessagesParameter(userId: '9', name: 'b', image: '', hasColorName: false));
      await entry.get<Future<void> Function(BuildContext, bool)>('openInbox')!(_Ctx(), true);
      expect(chat.opened, ['dm:9', 'inbox:true']);
      expect(entry.get<ValueListenable<int>>('unreadCount')!.value, 3);
    });
  });

  group('games.launch', () {
    test('without games: nobody fills it', () async {
      expect(Places.entries('games.launch'), isEmpty);
      expect(await Places.call('games.launch', {'url': 'x'}), isNull);
    });

    test('the games feature launches what it is given', () async {
      final games = _Games();
      Places.register('games.launch', games.entry);
      final answer = await Places.call(
          'games.launch', {'url': 'https://g?x=1', 'gameId': 5, 'inRoom': true});
      expect(answer, isNotNull);
      expect(games.launched.single['gameId'], 5);
      expect(games.launched.single['inRoom'], isTrue);
    });
  });

  group('LookPreview', () {
    testWidgets('the store gets the preview of the kind it asks for',
        (tester) async {
      Places.register(
          mallLookPreviewPlace,
          PlaceEntry(id: LookPreviewKind.entrance, feature: 'voice_rooms', data: {
            'build': (BuildContext _, Map<String, Object?> item) =>
                Text((item['name'] as String?) ?? '', textDirection: TextDirection.ltr),
          }));
      await tester.pumpWidget(Builder(builder: (c) {
        final w = lookPreviewFor(
            LookPreviewKind.entrance, c, const TestMallBagParam(name: 'wabble'));
        expect(lookPreviewFor(LookPreviewKind.profileFrame, c,
            const TestMallBagParam()), isNull);
        return w!;
      }));
      expect(find.text('wabble'), findsOneWidget);
    });

    testWidgets('the room closed: no preview, the store draws its own',
        (tester) async {
      Places.register(
          mallLookPreviewPlace,
          PlaceEntry(id: 'special_id', feature: 'voice_rooms', data: {
            'build': (BuildContext _, Map<String, Object?> __) => const SizedBox(),
          }));
      AppFeatures.applyFromJson({'voice_rooms': {'enabled': false}});
      await tester.pumpWidget(Builder(builder: (c) {
        expect(lookPreviewFor('special_id', c,
            const TestMallBagParam()), isNull);
        return const SizedBox();
      }));
    });
  });

  group('realtime events', () {
    final seen = <String>[];
    setUp(seen.clear);

    void register() {
      realtimeEventHandlers
        ..register(RealtimeEventHandler(
            id: 'gift_banner',
            feature: 'gift',
            handle: (p) => seen.add('gift:$p'),
            sessionIdOf: (p) => p is Map ? p['room_id'] : null))
        ..register(RealtimeEventHandler(
            id: 'room_boom_rewards',
            feature: 'voice_rooms',
            skipWhenInSession: true,
            handle: (p) => seen.add('boom')))
        ..register(RealtimeEventHandler(
            id: 'game.win.event', handle: (p) => seen.add('game')));
    }

    test('an event nobody registered is not handled', () {
      expect(dispatchRealtimeEvent('gift_banner', {}, inSession: false), isFalse);
    });

    test('outside a room every event reaches its handler', () {
      register();
      expect(dispatchRealtimeEvent('gift_banner', {'room_id': 4}, inSession: false),
          isTrue);
      expect(dispatchRealtimeEvent('room_boom_rewards', {}, inSession: false),
          isTrue);
      expect(seen, ['gift:{room_id: 4}', 'boom']);
    });

    test('inside the banner\'s own room the in-room copy wins', () {
      register();
      expect(
          dispatchRealtimeEvent('gift_banner', {'room_id': 4},
              inSession: true, currentSessionId: '4'),
          isFalse);
      expect(
          dispatchRealtimeEvent('gift_banner', {'room_id': 5},
              inSession: true, currentSessionId: '4'),
          isTrue);
      expect(
          dispatchRealtimeEvent('room_boom_rewards', {},
              inSession: true, currentSessionId: '4'),
          isFalse);
      expect(
          dispatchRealtimeEvent('game.win.event', {},
              inSession: true, currentSessionId: '4'),
          isTrue);
      expect(seen, ['gift:{room_id: 5}', 'game']);
    });

    test('a closed feature drops its events', () {
      register();
      AppFeatures.applyFromJson({'gift': {'enabled': false}});
      expect(dispatchRealtimeEvent('gift_banner', {}, inSession: false), isFalse);
    });

    test('a handler that throws is reported and does not escape', () {
      realtimeEventHandlers.register(RealtimeEventHandler(
          id: 'bad', handle: (_) => throw StateError('payload')));
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);
      expect(dispatchRealtimeEvent('bad', null, inSession: false), isFalse);
      expect(errors.single.exception, isStateError);
    });
  });
}
