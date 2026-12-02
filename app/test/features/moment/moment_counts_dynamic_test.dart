import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_content/moment_content_screen.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_gift_button.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_item.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_content_test.dart' show openContent;
import 'moment_walk_harness.dart';

/// The like, comment and gift counts of a moment are written by AppNum.adaptive(tight: true): whole with grouping under 10,000
/// (999, 1,250, 9,999), shortened from it (10K, 100K). Walked through every place that draws one: the feed card, the content
/// screen, the profile list item and the gift button.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  const cases = <int, String>{999: '999', 1250: '1,250', 9999: '9,999', 10000: '10K', 100000: '100K'};

  Future<MomentBloc> load(WidgetTester tester, int n) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(likes: n, comments: n)]);
    answers['GET /moment/5/comment'] = <Object?>[];
    answers['GET /moment/5/like'] = <Object?>[];
    return di<MomentBloc>();
  }

  cases.forEach((n, shown) {
    testWidgets('feed card: $n likes and comments are written $shown', (tester) async {
      await load(tester, n);
      await pumpWalk(tester, const MomentPage());
      enterMomentTab();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(shown), findsNWidgets(2), reason: 'like and comment');
    });

    testWidgets('content screen: $n likes and comments are written $shown', (tester) async {
      final bloc = await load(tester, n);
      bloc.add(const FetchMomentData());
      await settle(tester);
      final moment = bloc.state.moments.first;
      await pumpWalk(tester, MomentContentScreen(momentId: 5, type: MomentType.popular, currentMoment: moment, currentMomentIndex: 0, momentBloc: bloc));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text(shown), findsAtLeastNWidgets(2), reason: 'like and comment');
    });

    testWidgets('profile item: $n likes and comments are written $shown', (tester) async {
      final bloc = await load(tester, n);
      bloc.add(const FetchMomentData());
      await settle(tester);
      final moment = bloc.state.moments.first;
      await pumpWalk(tester, Scaffold(body: MomentItem(moment: moment, currentMomentIndex: 0, momentType: MomentType.myMoment, momentBloc: bloc)));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(shown), findsNWidgets(2), reason: 'like and comment');
    });

    testWidgets('gift button: $n gifts are written $shown', (tester) async {
      await pumpWalk(tester, Scaffold(body: Center(child: MomentGiftButton(count: n, onTap: () {}))));
      expect(tester.takeException(), isNull);
      expect(find.text(shown), findsOneWidget);
    });
  });

  const labelCases = <int, String>{12: '12', 1250: '1,250', 9999: '9,999', 10000: '10K'};
  labelCases.forEach((n, shown) {
    testWidgets('feed card: the view-all-comments label writes $n as $shown', (tester) async {
      await load(tester, n);
      await pumpWalk(tester, const MomentPage());
      enterMomentTab();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('View all comments ($shown)'), findsOneWidget);
    });
  });

  testWidgets('gift list: 1250 senders are written 1,250', (tester) async {
    Places.register('gift.open', const PlaceEntry(id: 'gift'));
    answers['GET /moments/users/5/gifts'] = [
      for (var i = 1; i <= 1250; i++) {'id': i},
    ];
    await openContent(tester, authorUid: '7654321');
    await settle(tester);
    expect(find.text('Gift senders: 1,250'), findsOneWidget);
  });
}
