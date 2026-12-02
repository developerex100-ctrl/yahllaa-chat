import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

// The feed's order, from the top: the search, the row a feature offers (the statuses strip), the box "What's on your mind?", then the posts. There is no trending
// strip. With nobody in the place the page is the same without it and leaves no gap.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  void fillTheStrip() => Places.register(
        feedTopStripPlace,
        PlaceEntry(id: 'strip', feature: 'x', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('strip_row'), height: 72, width: 300)}),
      );

  Future<void> open(WidgetTester tester, {required bool strip, bool dark = false, bool rtl = false, String? shotName}) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    if (strip) fillTheStrip();
    await pumpWalk(tester, const MomentPage(), dark: dark, rtl: rtl);
    enterMomentTab();
    await settle(tester);
    if (shotName != null) await shot(tester, shotName);
  }

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;
  final search = find.byKey(const ValueKey('moment_search_entry'));
  final row = find.byKey(const ValueKey('strip_row'));
  final composer = find.text("What's on your mind?");
  final post = find.textContaining('Hello there');

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      final mode = '${dark ? 'dark' : 'light'} ${rtl ? 'ar' : 'en'}';
      testWidgets('search, the statuses row, the box, the posts ($mode)', (tester) async {
        await open(tester, strip: true, dark: dark, rtl: rtl, shotName: 'stories-under-search-${rtl ? 'ar' : 'en'}-${dark ? 'dark' : 'light'}');
        expect(top(tester, search), lessThan(top(tester, row)));
        expect(top(tester, row), lessThan(top(tester, composer)));
        expect(top(tester, composer), lessThan(top(tester, post)));
        // right under the search: the gap is the search's own margin, not a strip's height
        expect(top(tester, row) - tester.getBottomLeft(search).dy, lessThan(24));
      });
    }
  }

  testWidgets('there is no trending strip: no card, no title, no request', (tester) async {
    await open(tester, strip: true);
    expect(find.byKey(const ValueKey('trend_card')), findsNothing);
    expect(find.text('Trending now'), findsNothing);
    expect(sent.where((s) => s.path.contains('trending')), isEmpty);
  });

  testWidgets('without the statuses feature the page works and the box comes right under the search', (tester) async {
    await open(tester, strip: false);
    expect(row, findsNothing);
    expect(find.byType(PlaceView), findsNothing);
    expect(top(tester, search), lessThan(top(tester, composer)));
    expect(top(tester, composer), lessThan(top(tester, post)));
    // measured against the same page with a 72-high row: the row's height and its gap are gone, not left empty
    final bare = top(tester, composer) - tester.getBottomLeft(search).dy;
    await tester.pumpWidget(const SizedBox());
    await open(tester, strip: true);
    final withRow = top(tester, composer) - tester.getBottomLeft(search).dy;
    expect(withRow - bare, greaterThanOrEqualTo(72), reason: 'no empty room where the row would be');
  });

  testWidgets('an entry saying shown is false leaves no row and no room, and the row comes back when it turns true', (tester) async {
    final shown = ValueNotifier<bool>(false);
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    Places.register(
      feedTopStripPlace,
      PlaceEntry(id: 'strip', feature: 'x', data: {'shown': shown, 'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('strip_row'), height: 72, width: 300)}),
    );
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
    expect(row, findsNothing);
    expect(find.byType(PlaceView), findsNothing);
    final hiddenGap = top(tester, composer) - tester.getBottomLeft(search).dy;
    shown.value = true;
    await tester.pump();
    expect(row, findsOneWidget);
    expect(top(tester, composer) - tester.getBottomLeft(search).dy, greaterThanOrEqualTo(hiddenGap + 72));
    shown.value = false;
    await tester.pump();
    expect(row, findsNothing);
    expect(top(tester, composer) - tester.getBottomLeft(search).dy, hiddenGap);
  });

  testWidgets('pulling the page down calls the refresh of each entry of the top strip place once, and the feed asks for its first page again', (tester) async {
    var calls = 0;
    var others = 0;
    Places.register(
      feedTopStripPlace,
      PlaceEntry(id: 'a', feature: 'x', data: {
        'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('strip_row'), height: 72, width: 300),
        'refresh': () async => calls++,
      }),
    );
    Places.register(feedTopStripPlace, PlaceEntry(id: 'b', feature: 'y', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(height: 10)}));
    Places.register(feedTopStripPlace, PlaceEntry(id: 'c', feature: 'z', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(height: 10), 'refresh': () => others++}));
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
    final feeds = sent.where((s) => s.path == '/moments/feed').length;

    await tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
    await settle(tester);

    expect(calls, 1, reason: 'the entry that handed a refresh is told once');
    expect(others, 1, reason: 'a callback that is not async is told too');
    expect(sent.where((s) => s.path == '/moments/feed').length, feeds + 1, reason: 'the feed asked for its first page again');
  });

  testWidgets('with nobody in the place the pull still refreshes the feed', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
    final feeds = sent.where((s) => s.path == '/moments/feed').length;

    await tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
    await settle(tester);

    expect(sent.where((s) => s.path == '/moments/feed').length, feeds + 1);
  });
}
