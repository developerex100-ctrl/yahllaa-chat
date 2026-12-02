import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/component/add_moment/add_moment_screen.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/moment_search_screen.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

/// The moments page of a moments-only install over the server's own answers: the one feed (no tabs), asked by cursor, the trending strip,
/// the row a feature may put on top, the search, the like, the view after half a second, the composer.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  Future<void> open(WidgetTester tester, {bool dark = false, bool rtl = false, double scale = 1}) async {
    await pumpWalk(tester, const MomentPage(), dark: dark, rtl: rtl, textScale: scale);
    enterMomentTab();
    await settle(tester);
  }

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        for (final full in [false, true]) {
          final mode = '${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} x$scale ${full ? 'full' : 'empty'}';
          testWidgets('feed $mode draws without errors', (tester) async {
            answers['GET /moments/feed'] = feedAnswer(full
                ? [serverMoment(firstComment: 'Great shot', followsAuthor: true), serverMoment(id: 6, text: 'Second', liked: true, images: ['moments/a.png'])]
                : <Object?>[]);
            await open(tester, dark: dark, rtl: rtl, scale: scale);
            expect(tester.takeException(), isNull);
            expect(sent.map((s) => s.path), contains('/moments/feed'));
            expect(find.textContaining('Hello there'), full ? findsOneWidget : findsNothing);
            await shot(tester, 'feed-${dark ? 'dark' : 'light'}-${rtl ? 'rtl' : 'ltr'}-x$scale-${full ? 'full' : 'empty'}');
          });
        }
      }
    }
  }

  testWidgets('there are no tabs: no old feed type is asked', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    await open(tester);
    expect(find.byType(AppTabBar), findsNothing);
    expect(find.text('Latest'), findsNothing);
    expect(find.text('Popular moments'), findsNothing);
    expect(sent.where((s) => s.path == '/moment'), isEmpty);
  });

  testWidgets('the next page is asked with the cursor the last answer gave, and a moment is not shown twice', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()], next: 'a:5', more: true);
    answers['GET /moments/feed?cursor=a%3A5'] = feedAnswer([serverMoment(), serverMoment(id: 6, text: 'Second')]);
    await open(tester);
    final bloc = di<MomentBloc>();
    expect(bloc.state.feedCursor, 'a:5');
    bloc.add(const FetchMomentData());
    await settle(tester);
    expect(sent.where((s) => s.path == '/moments/feed').map((s) => s.uri.queryParameters['cursor']).toList(), [null, 'a:5']);
    expect(bloc.state.moments.map((m) => m.momentId).toList(), [5, 6]);
  });

  testWidgets('a row a feature puts on top is drawn, and with nobody there it takes no room', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    await open(tester);
    expect(find.byType(PlaceView), findsNothing, reason: 'nobody in the place: no widget and no room');

    await tester.pumpWidget(const SizedBox());
    Places.register(
      feedTopStripPlace,
      PlaceEntry(id: 'strip', feature: 'x', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('top_strip_row'), height: 40)}),
    );
    await open(tester);
    expect(find.byKey(const ValueKey('top_strip_row')), findsOneWidget);
  });

  testWidgets('a card is seen after half a second on screen, once', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    await open(tester);
    await tester.pump(MomentFeedCard.seenAfter + const Duration(milliseconds: 100));
    await tester.pump(MomentFeedCard.seenAfter + const Duration(milliseconds: 100));
    expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/view'), hasLength(1));
  });

  testWidgets('the composer box opens the composer', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('composer_prompt_pill')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AddMomentScreen), findsOneWidget);
  });

  testWidgets('a double tap on the picture likes the moment and a second one does not take it back', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(likes: 3, images: ['moments/a.png'])]);
    answers['POST /moment/5/like'] = envelope(null, message: 'Success');
    await open(tester);
    final media = find.byKey(const ValueKey('feed_post_media'));
    await tester.tap(media);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(media);
    await settle(tester);
    expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/like'), hasLength(1));
    expect(find.text('4'), findsOneWidget);
    await tester.tap(media);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(media);
    await settle(tester);
    expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/like'), hasLength(1));
  });

  testWidgets('the like heart posts the like and moves the count at once', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(likes: 3)]);
    answers['POST /moment/5/like'] = envelope(null, message: 'Success');
    await open(tester);
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('feed_post_like')));
    await settle(tester);
    expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/like'), hasLength(1));
    expect(find.text('4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Follow shows on someone else\'s moment only, and the counts are formatted', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(likes: 2400), serverMoment(id: 6, userId: 3, text: 'Mine'), serverMoment(id: 7, text: 'Followed', followsAuthor: true)]);
    await open(tester);
    expect(find.byKey(const ValueKey('moment_follow_pill')), findsOneWidget);
    expect(find.text('2,400'), findsWidgets);
  });

  group('search', () {
    testWidgets('the search box opens the search; typing asks after the pause and shows the count and the marked words', (tester) async {
      answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
      answers['GET /moments/search?q=morning&page=1'] = searchAnswer([serverMoment(id: 8, text: 'Good morning all', firstComment: 'Good morning')], total: 3);
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('moment_search_entry')));
      await tester.pumpAndSettle();
      expect(find.byType(MomentSearchScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'morning');
      await tester.pump(const Duration(milliseconds: 100));
      expect(sent.where((s) => s.path == '/moments/search'), isEmpty, reason: 'the typing has not paused yet');
      await tester.pump(MomentSearchScreen.pause);
      await settle(tester);
      expect(sent.where((s) => s.path == '/moments/search').single.uri.queryParameters, {'q': 'morning', 'page': '1'});
      expect(find.byKey(const ValueKey('moment_search_count')), findsOneWidget);
      expect(find.textContaining('3 results'), findsOneWidget);
      expect(find.byKey(const ValueKey('feed_post_card')), findsOneWidget);
      await shot(tester, 'search-results');
    });

    testWidgets('nothing found says so with the quiet disc', (tester) async {
      answers['GET /moments/search?q=zzz&page=1'] = searchAnswer([], total: 0);
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('moment_search_entry')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(MomentSearchScreen.pause);
      await settle(tester);
      expect(find.byKey(const ValueKey('quiet_disc')), findsOneWidget);
      expect(find.text('No results'), findsOneWidget);
      await shot(tester, 'search-nores');
    });
  });
}
