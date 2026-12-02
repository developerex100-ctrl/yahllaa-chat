import 'package:general/src/features/gift/gift_types.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/constants/enums.dart';

/// What a gift feature fills for the places that are not a room: the `gift.host` place and the `gift.open` action.
class _Surface {
  Map<String, Object?>? opened;

  void fill() {
    Places.register(
        'gift.open',
        PlaceEntry(id: 'gift', data: {
          'call': (Map<String, Object?> args) async {
            opened = args['target'] as Map<String, Object?>;
            return <String, Object?>{};
          },
        }));
    Places.register(
        'gift.host',
        PlaceEntry(id: 'gift', data: {
          'builder': (BuildContext context, Map<String, Object?> args) =>
              Column(children: [args['child'] as Widget, const Text('overlay')]),
        }));
  }
}

Widget _host(Widget child) => Places.entry('gift.host', 'gift') == null
    ? child
    : PlaceView('gift.host', id: 'gift', args: {'child': child});

void main() {
  tearDown(() {
    Places.clear();
    PayloadKeys.clear();
  });

  group('the gift places', () {
    testWidgets('without a gift feature the host is the child and nothing opens', (tester) async {
      expect(Places.entries('gift.open'), isEmpty);
      late BuildContext captured;
      await tester.pumpWidget(Builder(builder: (c) {
        captured = c;
        return _host(const Text('feed', textDirection: TextDirection.ltr));
      }));
      expect(find.text('feed'), findsOneWidget);
      expect(await Places.call('gift.open', {'context': captured, 'target': {'userId': '1'}, 'transport': const {}}), isNull);
    });

    testWidgets('a filled surface draws its layer and opens for the target', (tester) async {
      final surface = _Surface()..fill();
      expect(Places.entries('gift.open'), isNotEmpty);
      late BuildContext captured;
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(builder: (c) {
          captured = c;
          return _host(const Text('feed'));
        }),
      ));
      expect(find.text('overlay'), findsOneWidget);
      await Places.call('gift.open',
          {'context': captured, 'target': {'userId': '7', 'userName': 'n'}, 'transport': const {}});
      expect(surface.opened?['userId'], '7');
    });
  });

  group('the gift contract', () {
    test('a bag send is told from its type and costs unit price times count', () {
      final bag = GiftSendRequest(
        giftId: '1',
        gift: null,
        count: '3',
        unitPrice: 10,
        pickedCount: 3,
        recipientIds: const ['9'],
        recipientNames: const ['n'],
        giftType: TypeGift.bag.value,
        myCoins: 100,
      );
      expect(bag.isBag, isTrue);
      expect(bag.totalCost, 30);
    });
  });

  group('PayloadKeys', () {
    test('a registered key gets its value from the answer', () {
      dynamic got = 'unset';
      PayloadKeys.listen('gift_combo', (v) => got = v);
      PayloadKeys.deliver({'gift_combo': {'a': 1}, 'other': 2});
      expect(got, {'a': 1});
    });

    test('an answer without the key still reaches the owner, as null', () {
      dynamic got = 'unset';
      PayloadKeys.listen('gift_combo', (v) => got = v);
      PayloadKeys.deliver({'other': 2});
      expect(got, isNull);
    });

    test('registering a key again replaces its handler', () {
      var first = 0, second = 0;
      PayloadKeys.listen('k', (_) => first++);
      PayloadKeys.listen('k', (_) => second++);
      PayloadKeys.deliver({'k': 1});
      expect([first, second], [0, 1]);
    });

    test('with nobody listening it does nothing', () {
      PayloadKeys.deliver({'gift_combo': 1});
    });
  });
}
