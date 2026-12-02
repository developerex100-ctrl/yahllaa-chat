import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/features/room/room_scene.dart';

/// The room screen's places in the base: any feature (gifts, lucky box, live,
/// music, VIP) fills them with neutral types; the room draws and dispatches
/// without naming them.
void main() {
  // The room feature provides its channel when its module registers; every
  // test here starts from a build where nobody has.
  setUp(RoomChannels.clear);

  tearDown(() {
    AppFeatures.reset();
    for (final r in [
      roomOverlays,
      roomTools,
      roomHeaderItems,
      roomMessageHandlers,
      roomChatLines,
      roomSessionListeners,
    ]) {
      r.clear();
    }
  });

  const room = RoomSceneContext(roomId: '4', ownerId: '1', isHost: true);

  test('every room place starts empty', () {
    expect(roomOverlays.visible(), isEmpty);
    expect(roomTools.visible(), isEmpty);
    expect(roomHeaderItems.visible(), isEmpty);
    expect(roomMessageHandlers.visible(), isEmpty);
    expect(roomChatLines.visible(), isEmpty);
    expect(roomSessionListeners.visible(), isEmpty);
  });

  group('messages', () {
    test('a message reaches the handler of its type only', () {
      final seen = <String>[];
      roomMessageHandlers
        ..register(RoomMessageHandler(
            id: 'gift', feature: 'gift', handle: (m, _) => seen.add('gift:${m.data['n']}')))
        ..register(RoomMessageHandler(
            id: 'music', feature: 'music', handle: (m, _) => seen.add('music')));
      expect(
          dispatchRoomMessage(
              const RoomMessage(type: 'gift', data: {'n': 3}), null),
          isTrue);
      expect(seen, ['gift:3']);
    });

    test('an unknown type or a closed feature is not handled', () {
      roomMessageHandlers.register(
          RoomMessageHandler(id: 'gift', feature: 'gift', handle: (_, __) {}));
      expect(dispatchRoomMessage(const RoomMessage(type: 'pk', data: {}), null),
          isFalse);
      AppFeatures.applyFromJson({'gift': {'enabled': false}});
      expect(
          dispatchRoomMessage(const RoomMessage(type: 'gift', data: {}), null),
          isFalse);
    });

    test('a handler that throws is reported, the loop goes on', () {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);
      roomMessageHandlers.register(RoomMessageHandler(
          id: 'gift', handle: (_, __) => throw StateError('bad body')));
      expect(
          dispatchRoomMessage(const RoomMessage(type: 'gift', data: {}), null),
          isFalse);
      expect(errors.single.exception, isStateError);
    });
  });

  testWidgets('a chat line is drawn by the feature of its type, else skipped',
      (tester) async {
    roomChatLines.register(RoomChatLine(
        id: 'lucky_gift',
        feature: 'gift',
        builder: (_, m, size) => Text('${m.data['coins']}@$size',
            textDirection: TextDirection.ltr)));
    await tester.pumpWidget(Builder(builder: (c) {
      expect(
          roomChatLineFor(c, const RoomMessage(type: 'text', data: {}), 12),
          isNull);
      return roomChatLineFor(c,
          const RoomMessage(type: 'lucky_gift', data: {'coins': 50}), 12)!;
    }));
    expect(find.text('50@12.0'), findsOneWidget);
  });

  test('session hooks all run, in order, even when one throws', () {
    final seen = <String>[];
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    roomSessionListeners
      ..register(RoomSessionListener(
          id: 'music', order: 2, onExit: () => seen.add('music')))
      ..register(RoomSessionListener(
          id: 'gift', order: 1, onExit: () => throw StateError('x')))
      ..register(RoomSessionListener(
          id: 'lucky_box',
          order: 3,
          onEnter: (r) => seen.add('enter ${r.roomId}')));
    runRoomSessionListeners((h) => h.onExit?.call());
    runRoomSessionListeners((h) => h.onEnter?.call(room));
    expect(seen, ['music', 'enter 4']);
    expect(errors, hasLength(1));
  });

  testWidgets('overlays, tools and header items draw from the scene context',
      (tester) async {
    roomOverlays.register(RoomOverlay(
        id: 'gift',
        order: 1,
        builder: (_, r) => Text('overlay ${r.roomId}',
            textDirection: TextDirection.ltr)));
    roomTools.register(RoomTool(
        id: 'music',
        order: 1,
        placement: RoomToolPlacement.sheet,
        builder: (_, r) => const SizedBox()));
    roomHeaderItems.register(RoomHeaderItem(
        id: 'vip', order: 1, feature: 'vip', builder: (_, __) => const SizedBox()));
    await tester.pumpWidget(Builder(
        builder: (c) => roomOverlays.visible().single.builder(c, room)));
    expect(find.text('overlay 4'), findsOneWidget);
    expect(roomTools.visible().single.placement, RoomToolPlacement.sheet);
    AppFeatures.applyFromJson({'vip': {'enabled': false}});
    expect(roomHeaderItems.visible(), isEmpty);
  });

  test('a floating tool is neither a bar button nor a sheet row', () {
    roomTools.register(RoomTool(
        id: 'lucky_box_floating',
        order: 1,
        placement: RoomToolPlacement.floating,
        builder: (_, __) => const SizedBox()));
    roomTools.register(RoomTool(
        id: 'gift', order: 2, builder: (_, __) => const SizedBox()));
    final all = roomTools.visible();
    List<String> ids(RoomToolPlacement p) =>
        all.where((t) => t.placement == p).map((t) => t.id).toList();
    expect(ids(RoomToolPlacement.floating), ['lucky_box_floating']);
    expect(ids(RoomToolPlacement.bar), ['gift']);
    expect(ids(RoomToolPlacement.sheet), isEmpty);
  });

  test('providing the channel again replaces it (a container rebuild)', () {
    final first = <String>[];
    final second = <String>[];
    RoomChannels.provide(_Channel(first));
    RoomChannels.provide(_Channel(second));
    RoomChannels.current.showSystemLine('hi');
    expect(first, isEmpty);
    expect(second, ['system hi']);
  });

  test('outside a room build nothing is sent; the room provides the channel',
      () {
    expect(RoomChannels.available, isFalse);
    expect(RoomChannels.current, same(RoomChannels.none));
    RoomChannels.current.sendChat('lucky_gift_winner', userData: {'a': 1});
    final sent = <String>[];
    RoomChannels.provide(_Channel(sent));
    expect(RoomChannels.available, isTrue);
    RoomChannels.current.sendChat('lucky_gift_winner', userData: {'a': 1});
    RoomChannels.current.showSystemLine('hi');
    RoomChannels.current.sendRoomData({'type': 'lucky_box'});
    expect(sent, ['chat lucky_gift_winner {a: 1}', 'system hi', 'data {type: lucky_box}']);
  });
}

class _Channel implements RoomChannel {
  _Channel(this.sent);
  final List<String> sent;

  @override
  void sendChat(String message, {Map<String, dynamic>? userData}) =>
      sent.add('chat $message $userData');

  @override
  void showSystemLine(String text) => sent.add('system $text');

  @override
  void sendRoomData(Map<String, dynamic> data) => sent.add('data $data');
}
