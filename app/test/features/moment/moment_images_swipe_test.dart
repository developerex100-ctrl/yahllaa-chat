import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_details/moment_details_screen.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_content_item.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_item.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

// A moment of several pictures is swiped sideways in the feed: one page per picture, the dots and the counter follow the page.
// A moment of one picture has neither.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  Future<void> open(WidgetTester tester, List<String> images) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(images: images)]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
  }

  testWidgets('two pictures: two pages, two dots, the counter follows the swipe', (tester) async {
    await open(tester, ['a.jpg', 'b.jpg']);
    final pager = find.byKey(const ValueKey('moment_images_pager'));
    expect(pager, findsOneWidget);
    expect(tester.widget<PageView>(pager).childrenDelegate.estimatedChildCount, 2);
    expect(find.descendant(of: find.byKey(const ValueKey('moment_images_dots')), matching: find.byType(AnimatedContainer)), findsNWidgets(2));
    expect(find.text('1/2'), findsOneWidget);
    await tester.drag(pager, const Offset(-300, 0));
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);
    await tester.drag(pager, const Offset(300, 0));
    await settle(tester);
    expect(find.text('1/2'), findsOneWidget);
  });

  testWidgets('one picture: no pager, no dots, no counter', (tester) async {
    await open(tester, ['a.jpg']);
    expect(find.byKey(const ValueKey('moment_images_pager')), findsNothing);
    expect(find.byKey(const ValueKey('moment_images_dots')), findsNothing);
    expect(find.byKey(const ValueKey('moment_images_counter')), findsNothing);
  });

  Color? dotColor(WidgetTester tester, int i) {
    final dots = find.descendant(of: find.byKey(const ValueKey('moment_images_dots')), matching: find.byType(AnimatedContainer));
    return ((tester.widget<AnimatedContainer>(dots.at(i)).decoration) as BoxDecoration).color;
  }

  testWidgets('the dot of the open page differs from the others and follows the swipe', (tester) async {
    await open(tester, ['a.jpg', 'b.jpg', 'c.jpg']);
    final pager = find.byKey(const ValueKey('moment_images_pager'));
    expect(dotColor(tester, 0), isNot(dotColor(tester, 1)));
    expect(dotColor(tester, 1), dotColor(tester, 2));
    await tester.drag(pager, const Offset(-300, 0));
    await settle(tester);
    expect(dotColor(tester, 1), isNot(dotColor(tester, 0)));
    expect(dotColor(tester, 0), dotColor(tester, 2));
  });

  testWidgets('a tap on the second picture opens the viewer at the second picture', (tester) async {
    await open(tester, ['a.jpg', 'b.jpg']);
    final pager = find.byKey(const ValueKey('moment_images_pager'));
    await tester.drag(pager, const Offset(-300, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(pager);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
    final err = tester.takeException();
    expect(err, isNull);
    expect(find.byType(MomentDetailstScreen), findsOneWidget, reason: "pushed: $pushed");
    expect(tester.widget<MomentDetailstScreen>(find.byType(MomentDetailstScreen)).imageIndex, 1);
  });

  MomentEntity entity(List<String> images) => MomentModel.fromJson(serverMoment(images: images));

  for (final which in ['MomentItem', 'MomentContentItem']) {
    Widget build(List<String> images) => which == 'MomentItem'
        ? MomentItem(moment: entity(images), currentMomentIndex: 0, momentType: MomentType.myMoment, momentBloc: di<MomentBloc>())
        : MomentContentItem(moment: entity(images), currentMomentIndex: 0, type: MomentType.myMoment, momentBloc: di<MomentBloc>());

    testWidgets('$which: two pictures show the pager, dots and counter', (tester) async {
      await pumpWalk(tester, Scaffold(body: SingleChildScrollView(child: build(['a.jpg', 'b.jpg']))));
      expect(find.byKey(const ValueKey('moment_images_pager')), findsOneWidget);
      expect(find.byKey(const ValueKey('moment_images_dots')), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
    });

    testWidgets('$which: one picture shows no pager, no dots, no counter', (tester) async {
      await pumpWalk(tester, Scaffold(body: SingleChildScrollView(child: build(['a.jpg']))));
      expect(find.byKey(const ValueKey('moment_images_pager')), findsNothing);
      expect(find.byKey(const ValueKey('moment_images_dots')), findsNothing);
      expect(find.byKey(const ValueKey('moment_images_counter')), findsNothing);
    });
  }
}
