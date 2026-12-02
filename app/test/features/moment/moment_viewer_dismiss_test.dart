import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_details/moment_details_screen.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

// The full screen picture of a moment: a drag up or down moves the picture with the finger and fades the black behind it, closes it past a
// distance (or on a flick) and puts it back before that; the feed under it is where it was; several pictures still swipe sideways; the words
// are white on a dark gradient.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  final picture = find.byKey(const ValueKey('moment_viewer_picture'));
  final backdrop = find.byKey(const ValueKey('moment_viewer_backdrop'));

  Future<void> openViewer(WidgetTester tester, {List<String> images = const ['a.jpg'], String text = 'A little break from the busy day'}) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(images: images, text: text)]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('feed_post_media')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400)); // the double tap that likes waits before a single tap counts
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MomentDetailstScreen), findsOneWidget);
  }

  double dy(WidgetTester tester) => tester.widget<Transform>(picture).transform.getTranslation().y;
  double fade(WidgetTester tester) => (tester.widget<ColoredBox>(backdrop).color).a;

  testWidgets('the picture follows the finger and the black behind it fades', (tester) async {
    await openViewer(tester);
    expect(fade(tester), 1);
    final g = await tester.startGesture(tester.getCenter(picture));
    await g.moveBy(const Offset(0, 40));
    await g.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(dy(tester), closeTo(100, 1));
    expect(fade(tester), lessThan(1));
    expect(fade(tester), greaterThan(0));
    await g.up();
    await settle(tester); await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a short drag settles back in place and the viewer stays', (tester) async {
    await openViewer(tester);
    final g = await tester.startGesture(tester.getCenter(picture));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 50));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await settle(tester); await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MomentDetailstScreen), findsOneWidget);
    expect(dy(tester), 0);
    expect(fade(tester), 1);
  });

  for (final direction in [1.0, -1.0]) {
    testWidgets('a long drag ${direction > 0 ? 'down' : 'up'} closes the viewer and the feed is where it was', (tester) async {
      await openViewer(tester);
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
      final before = scroll.position.pixels;
      final g = await tester.startGesture(tester.getCenter(picture));
      await g.moveBy(Offset(0, direction * 60));
      await g.moveBy(Offset(0, direction * 120));
      await tester.pump(const Duration(milliseconds: 300));
      await g.up();
      await settle(tester); await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(MomentDetailstScreen), findsNothing);
      expect(find.byType(MomentPage), findsOneWidget);
      expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, before);
    });
  }

  testWidgets('a quick flick closes it even a short way', (tester) async {
    await openViewer(tester);
    await tester.fling(picture, const Offset(0, 90), 2500);
    await settle(tester); await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MomentDetailstScreen), findsNothing);
  });

  testWidgets('with several pictures a sideways swipe changes the picture and never closes the viewer', (tester) async {
    await openViewer(tester, images: ['a.jpg', 'b.jpg', 'c.jpg']);
    expect(find.descendant(of: find.byType(MomentDetailstScreen), matching: find.text('1/3')), findsOneWidget);
    await tester.drag(picture, const Offset(-300, 0));
    await settle(tester); await tester.pump(const Duration(milliseconds: 400));
    expect(find.descendant(of: find.byType(MomentDetailstScreen), matching: find.text('2/3')), findsOneWidget);
    expect(find.byType(MomentDetailstScreen), findsOneWidget);
    await tester.drag(picture, const Offset(300, 0));
    await settle(tester); await tester.pump(const Duration(milliseconds: 400));
    expect(find.descendant(of: find.byType(MomentDetailstScreen), matching: find.text('1/3')), findsOneWidget);
  });

  testWidgets('the close mark closes it', (tester) async {
    await openViewer(tester);
    await tester.tap(find.byKey(const ValueKey('moment_viewer_close')));
    await settle(tester); await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MomentDetailstScreen), findsNothing);
  });

  testWidgets('the words are white, on a dark gradient from the bottom', (tester) async {
    await openViewer(tester);
    final caption = tester.widget<Text>(find.byKey(const ValueKey('moment_viewer_caption')));
    expect(caption.style!.color, const Color(0xFFFFFFFF));
    expect(caption.maxLines, 3);
    final scrim = tester.widget<DecoratedBox>(find.byKey(const ValueKey('moment_viewer_bottom_scrim')));
    final gradient = (scrim.decoration as BoxDecoration).gradient! as LinearGradient;
    expect(gradient.colors.first.a, closeTo(0.86, 0.01));
    expect(gradient.begin, Alignment.bottomCenter);
  });

  testWidgets('the words sit 96 above the bottom edge, over the action row', (tester) async {
    Places.register('gift.open', PlaceEntry(id: 'gift', data: {'call': (Map<String, Object?> a) async => <String, Object?>{}}));
    await openViewer(tester);
    final caption = tester.getBottomLeft(find.byKey(const ValueKey('moment_viewer_caption')));
    expect(812 - caption.dy, closeTo(96, 1));
    expect(tester.getTopLeft(find.descendant(of: find.byType(MomentDetailstScreen), matching: find.byKey(const ValueKey('moment_gift_button')))).dy, greaterThan(caption.dy));
  });

  testWidgets('a long text is cut at three lines and "Show more" opens the rest', (tester) async {
    await openViewer(tester, text: List.filled(60, 'a very long sentence').join(' '));
    expect(find.byKey(const ValueKey('moment_viewer_more')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('moment_viewer_more')));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const ValueKey('moment_viewer_caption'))).maxLines, isNull);
    expect(find.byKey(const ValueKey('moment_viewer_more')), findsNothing);
  });
}
