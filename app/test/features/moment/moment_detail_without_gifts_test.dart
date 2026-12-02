import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show AppButton, AppQuietDisc, AppRole, ImageWidget;
import 'package:general/src/features/moment/moment_assets.dart';
import 'package:general/src/features/moment/presentation/view/component/gift_list/gift_list.dart';

import 'moment_walk_content_test.dart' show openContent;
import 'moment_walk_harness.dart';

// The moment detail without the gifts feature draws nothing of gifts and asks the server nothing about them; with it, the list is there.
// The empty comments and likes tabs say so in their own words, with a picture of ours and no refresh button.
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('no gifts feature: no gift list, no gift title, no gift request', (tester) async {
    await openContent(tester, authorUid: '7654321');
    expect(find.byType(GiftListView), findsNothing);
    expect(find.text('Gift list'), findsNothing);
    expect(find.textContaining('Gift senders'), findsNothing);
    expect(sent.where((s) => s.path.contains('/gifts')), isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final withGifts in [false, true]) {
    testWidgets('the refresh asks for the gifts only with the gifts feature (${withGifts ? 'with' : 'without'})', (tester) async {
      if (withGifts) Places.register('gift.open', const PlaceEntry(id: 'gift'));
      answers['GET /moments/users/5/gifts'] = <Object?>[];
      await openContent(tester, authorUid: '7654321');
      final before = sent.where((s) => s.path == '/moments/users/5/gifts').length;
      expect(before, withGifts ? 1 : 0);
      await tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
      await tester.pump(const Duration(seconds: 1));
      expect(sent.where((s) => s.path == '/moments/users/5/gifts').length, withGifts ? 2 : 0);
    });
  }

  testWidgets('with the gifts feature the gift list is there and the list is asked for', (tester) async {
    Places.register('gift.open', const PlaceEntry(id: 'gift'));
    answers['GET /moments/users/5/gifts'] = <Object?>[];
    await openContent(tester, authorUid: '7654321');
    expect(find.byType(GiftListView), findsOneWidget);
    expect(sent.where((s) => s.path == '/moments/users/5/gifts'), isNotEmpty);
  });

  testWidgets('a new comment moves the count by one from the own count of the moment, not from the loaded page', (tester) async {
    await openContent(tester, authorUid: '7654321', commentCount: 12); // twelve comments, the first page holds two
    expect(find.text('Comments 12'), findsOneWidget);
    answers['POST /moment/5/comment'] = envelope(null, message: 'Success');
    await tester.enterText(find.byType(TextField).last, 'third');
    await tester.pump();
    await tester.tap(find.ancestor(of: find.byWidgetPredicate((w) => w is ImageWidget && w.image == MomentAssets.sendIcon), matching: find.byType(InkWell)));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Comments 13'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('the follow button text reads on the button color (${dark ? 'dark' : 'light'}): 4.5 to 1', (tester) async {
      await openContent(tester, authorUid: '7654321', dark: dark);
      final label = tester.widget<Text>(find.descendant(of: find.byType(InkWell), matching: find.text('Follow')).first);
      final ink = label.style!.color!;
      final fill = AppRole.accent;
      final hi = ink.computeLuminance() > fill.computeLuminance() ? ink : fill;
      final lo = hi == ink ? fill : ink;
      expect((hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05), greaterThanOrEqualTo(4.5));
    });
  }

  testWidgets('empty comments and likes: their own words, our picture, no refresh button', (tester) async {
    await openContent(tester, authorUid: '7654321', noComments: true);
    expect(find.text('No comments yet'), findsOneWidget);
    expect(find.text('Be the first to comment.'), findsOneWidget);
    expect(find.text('No moments found'), findsNothing);
    expect(find.text('Refresh'), findsNothing);
    expect(find.byType(AppButton), findsNothing);
    expect(find.byIcon(Icons.inbox_outlined), findsNothing);
    expect(find.byIcon(Icons.inbox), findsNothing);
    expect(find.byType(AppQuietDisc), findsOneWidget);
    expect(find.text('Write a comment…'), findsOneWidget);
    // the two labels read the same way round: the word, then the number
    expect(find.text('Comments 0'), findsOneWidget);
    expect(find.text('Likes 0'), findsOneWidget);

    await tester.tap(find.textContaining('Likes'));
    await tester.pumpAndSettle();
    expect(find.text('No likes yet'), findsOneWidget);
    expect(find.text('Be the first to like this moment.'), findsOneWidget);
    expect(find.byType(AppButton), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
