import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

// The moment card of the feed: no eye and no views; a gift button with the number of gifts the moment collected ("Gift" while it has none)
// that opens the gift sheet for the author with the moment as the place; the author's own moment shows the number and no tap.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  final opened = <Map<String, Object?>>[];

  void installGifts() {
    opened.clear();
    Places.register(
        'gift.open',
        PlaceEntry(id: 'gift', data: {
          'call': (Map<String, Object?> args) async {
            opened.add(args);
            return <String, Object?>{};
          },
        }));
  }

  Future<void> open(WidgetTester tester, Map<String, Object?> moment) async {
    answers['GET /moments/feed'] = feedAnswer([moment]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
  }

  Map<String, Object?> withGifts(int count, {int userId = 9}) => {...serverMoment(id: 5, userId: userId), 'gifts_count': count};

  testWidgets('the card has no eye and no views count', (tester) async {
    installGifts();
    await open(tester, withGifts(2));
    expect(find.byKey(const ValueKey('feed_post_views')), findsNothing);
    expect(find.text('2,400'), findsNothing);
  });

  testWidgets('the gift button shows the number of gifts, and "Gift" when there are none', (tester) async {
    installGifts();
    await open(tester, withGifts(1200));
    expect(tester.widget<Text>(find.byKey(const ValueKey('moment_gift_count'))).data, '1,200');
  });

  testWidgets('no gifts yet: the button says Gift', (tester) async {
    installGifts();
    await open(tester, withGifts(0));
    expect(tester.widget<Text>(find.byKey(const ValueKey('moment_gift_count'))).data, 'Gift');
  });

  testWidgets('a tap opens the gift sheet for the author, and the place is the moment', (tester) async {
    installGifts();
    await open(tester, withGifts(3));
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')));
    await tester.pump();
    expect(opened, hasLength(1));
    expect((opened.single['target']! as Map)['userId'], '9');
    final transport = opened.single['transport']! as Map<String, Object?>;
    expect(transport['placeId'], '5');
    expect(transport['ownerId'], '9');
    expect(transport['hasFixedRecipient'], true);
  });

  testWidgets('an accepted send adds its number to the card at once', (tester) async {
    installGifts();
    answers['POST /moment/5/gift'] = envelope(null, message: 'sent');
    await open(tester, withGifts(3));
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')));
    await tester.pump();
    final transport = opened.single['transport']! as Map<String, Object?>;
    final send = transport['customSend']! as Future<Map<String, Object?>> Function(Map<String, Object?>);
    final answer = await tester.runAsync(() => send({'count': 2, 'giftId': 7, 'isBag': false, 'idempotencyKey': 'k1'}));
    expect(answer, containsPair('message', 'sent'));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const ValueKey('moment_gift_count'))).data, '5');
  });

  testWidgets('a refused send changes nothing', (tester) async {
    installGifts();
    answers['POST /moment/5/gift'] = '{"success":false,"message":"no coins","data":null}';
    await open(tester, withGifts(3));
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')));
    await tester.pump();
    final send = (opened.single['transport']! as Map<String, Object?>)['customSend']! as Future<Map<String, Object?>> Function(Map<String, Object?>);
    final answer = await tester.runAsync(() => send({'count': 2, 'giftId': 7, 'isBag': false}));
    expect(answer, contains('failure'));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const ValueKey('moment_gift_count'))).data, '3');
  });

  testWidgets('the own moment shows the number and a tap does nothing', (tester) async {
    installGifts();
    await open(tester, withGifts(4, userId: 3));
    expect(tester.widget<Text>(find.byKey(const ValueKey('moment_gift_count'))).data, '4');
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')));
    await tester.pump();
    expect(opened, isEmpty);
  });

  testWidgets('without the gifts feature there is no gift button', (tester) async {
    await open(tester, withGifts(4));
    expect(find.byKey(const ValueKey('moment_gift_button')), findsNothing);
  });

  testWidgets('the follow pill is the small one with a plus', (tester) async {
    installGifts();
    await open(tester, withGifts(0));
    final pill = find.byKey(const ValueKey('moment_follow_pill'));
    expect(pill, findsOneWidget);
    expect(tester.getSize(pill).height, closeTo(32, 0.6));
  });
}
