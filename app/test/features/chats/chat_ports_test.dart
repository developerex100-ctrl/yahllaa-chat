import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/chats/common/share_wire.dart';

class _Recorder {
  final sent = <Map<String, Object?>>[];

  Future<Map<String, Object?>> call(Map<String, Object?> args) async {
    sent.add(args);
    return {'ok': true, 'message': 'sent'};
  }
}

void main() {
  setUpAll(() {
    ShareWire.register(ShareKind(prefix: 'share_item:', kind: 'Item', label: () => 'Item'));
    ShareWire.register(ShareKind(prefix: 'share_reel:', kind: 'Reel', label: () => 'Reels'));
  });
  tearDown(() {
    AppFeatures.reset();
    Places.clear();
  });

  Widget empty(BuildContext _, Map<String, Object?> __) => const SizedBox.shrink();

  PlaceEntry renderer(String type, String feature, PlaceWidgetBuilder build) =>
      PlaceEntry(id: type, feature: feature, data: {'builder': build});

  group('chat.message_renderers', () {
    PlaceEntry? rendererFor(String? type) =>
        type == null ? null : Places.entry('chat.message_renderers', type);

    test('nobody renders a type until a feature registers it', () {
      expect(rendererFor('CP'), isNull);
      expect(rendererFor(null), isNull);
    });

    test('finds the renderer of a type', () {
      Places.register('chat.message_renderers', renderer('CP', 'cp', empty));
      Places.register('chat.message_renderers', renderer('gift', 'gift', empty));
      expect(rendererFor('CP')!.feature, 'cp');
      expect(rendererFor('text'), isNull);
      expect(rendererFor(null), isNull);
    });

    test('a closed feature stops drawing its type: the chat falls back', () {
      Places.register('chat.message_renderers', renderer('CP', 'cp', empty));
      AppFeatures.applyFromJson({'cp': {'enabled': false}});
      expect(rendererFor('CP'), isNull);
    });

    testWidgets('the renderer gets the message as the chat hands it', (tester) async {
      Map<String, Object?>? seen;
      Places.register(
          'chat.message_renderers',
          renderer('CP', 'cp', (_, m) {
            seen = m;
            return const SizedBox.shrink();
          }));
      const message = <String, Object?>{
        'id': '9',
        'senderId': '4',
        'type': 'CP',
        'body': '{"a":1}',
        'isMine': true,
      };
      await tester.pumpWidget(PlaceView('chat.message_renderers', id: 'CP', args: message));
      expect(seen, same(message));
    });
  });

  group('chat.shared_item', () {
    Future<void> Function(BuildContext, String)? openerFor(String? kind) =>
        kind == null
            ? null
            : Places.entry('chat.shared_item', kind)
                ?.get<Future<void> Function(BuildContext, String)>('open');

    test('opens a shared item through the feature that registered Item', () async {
      final opened = <String>[];
      Places.register(
          'chat.shared_item',
          PlaceEntry(id: 'Item', feature: 'sample', data: {
            'open': (BuildContext _, String id) async => opened.add(id),
          }));
      final share = ShareWire.parse('share_item:k:My item\n:42:Item')!;
      await openerFor(share.kind)!(_FakeContext(), share.id);
      expect(opened, ['42']);
      expect(openerFor('Reel'), isNull);
      expect(openerFor(null), isNull);
    });

    test('the owning feature closed leaves the card inert', () {
      Places.register(
          'chat.shared_item',
          PlaceEntry(id: 'Reel', feature: 'reels', data: {
            'open': (BuildContext _, String __) async {},
          }));
      AppFeatures.applyFromJson({'reels': {'enabled': false}});
      expect(openerFor('Reel'), isNull);
    });
  });

  group('share.send', () {
    test('without chats there is nowhere to send: hidden, and a send gets no answer', () async {
      expect(Places.entries('share.send'), isEmpty);
      expect(
          await Places.call('share.send',
              {'audience': 'all', 'message': 'share_reel:k:x\n:1:Reel'}),
          isNull);
    });

    test('the chat feature fills it', () async {
      final chats = _Recorder();
      Places.register('share.send', PlaceEntry(id: 'chats', data: {'call': chats.call}));
      expect(Places.entries('share.send'), isNotEmpty);
      final reply = await Places.call('share.send', {
        'audience': 'allExcept',
        'userIds': [3, 5],
        'message': 'share_item:k:R\n:2:Item',
        'mediaUrl': 'cover.png',
      });
      expect(reply, {'ok': true, 'message': 'sent'});
      expect(chats.sent.single['audience'], 'allExcept');
      expect(chats.sent.single['userIds'], [3, 5]);
    });
  });
}

class _FakeContext extends Fake implements BuildContext {}
