import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/entities/gift_badge.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_badge_label.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_vip_badge.dart';

const _long = 'Weekly Star of the whole month';
const _longAr = 'نجم الأسبوع الكبير لكل الأصدقاء';

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr, bool still = false, double scale = 1}) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder:
      (_, __) => MaterialApp(
        builder:
            (context, home) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still, textScaler: TextScaler.linear(scale)),
              child: Directionality(textDirection: direction, child: home!),
            ),
        home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
      ),
);

Widget _badge(String text) => GiftEventBadge(badge: GiftBadge(text: text));

double _dx(WidgetTester tester) {
  final box = tester.getRect(find.byKey(const ValueKey('gift_badge_marquee')));
  final text = tester.getRect(find.descendant(of: find.byKey(const ValueKey('gift_badge_marquee')), matching: find.byType(Text)));
  return text.left - box.left;
}

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized() as TestWidgetsFlutterBinding;
    binding.platformDispatcher.views.first.physicalSize = const Size(375, 812);
    binding.platformDispatcher.views.first.devicePixelRatio = 1;
  });
  testWidgets('a short name is a plain text: no marquee, no controller', (tester) async {
    await tester.pumpWidget(_host(_badge('Week')));
    expect(find.byKey(const ValueKey('gift_badge_marquee')), findsNothing);
    expect(find.text('Week'), findsOneWidget);
  });

  testWidgets('a name longer than the badge walks: it waits, moves to show its end, waits, and comes back', (tester) async {
    await tester.pumpWidget(_host(_badge(_long)));
    expect(find.byKey(const ValueKey('gift_badge_marquee')), findsOneWidget);
    final box = tester.getRect(find.byKey(const ValueKey('gift_badge_marquee')));
    final start = _dx(tester);
    expect(start, 0, reason: 'starts with the beginning of the name');

    await tester.pump(const Duration(milliseconds: 500));
    expect(_dx(tester), 0, reason: 'waits a second first');

    await tester.pump(const Duration(milliseconds: 1500));
    expect(_dx(tester), lessThan(-1), reason: 'walking towards the end of the name');

    Rect text() => tester.getRect(find.descendant(of: find.byKey(const ValueKey('gift_badge_marquee')), matching: find.byType(Text)));
    var reached = false;
    for (var i = 0; i < 150 && !reached; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      reached = text().right <= box.right + 1;
    }
    expect(reached, isTrue, reason: 'the end of the name has been shown, to the last letter');
    expect(find.text(_long), findsOneWidget);

    var back = false;
    for (var i = 0; i < 150 && !back; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      back = _dx(tester) > -0.5;
    }
    expect(back, isTrue, reason: 'it comes back');
  });

  testWidgets('the walk never makes the badge wider than its maximum', (tester) async {
    await tester.pumpWidget(_host(_badge(_long)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.getRect(find.byType(GiftEventBadge)).width, lessThanOrEqualTo(62));
    }
  });

  testWidgets('right to left: an Arabic name starts at the right edge and walks to the right', (tester) async {
    await tester.pumpWidget(_host(_badge(_longAr), direction: TextDirection.rtl));
    final marquee = find.byKey(const ValueKey('gift_badge_marquee'));
    final box = tester.getRect(marquee);
    Rect text() => tester.getRect(find.descendant(of: marquee, matching: find.byType(Text)));
    expect(text().right, moreOrLessEquals(box.right, epsilon: 0.5), reason: 'starts at the reading edge');

    await tester.pump(const Duration(milliseconds: 2500));
    expect(text().right, greaterThan(box.right + 1), reason: 'moves right: the end of an RTL name is on the left');
    await tester.pump(const Duration(seconds: 5));
    expect(text().left, lessThanOrEqualTo(box.left + 1), reason: 'the last letter reaches the left edge');
  });

  testWidgets('an Arabic name in an English app is read right to left, an English one in an Arabic app left to right', (tester) async {
    await tester.pumpWidget(_host(_badge(_longAr)));
    var t = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('gift_badge_marquee')), matching: find.byType(Text)));
    expect(t.textDirection, TextDirection.rtl);

    await tester.pumpWidget(_host(_badge(_long), direction: TextDirection.rtl));
    t = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('gift_badge_marquee')), matching: find.byType(Text)));
    expect(t.textDirection, TextDirection.rtl, reason: 'neutral or latin text takes the screen direction');
  });

  testWidgets('reduced motion: nothing moves, and the badge text (already the smallest kit size) is never shrunk: it ends with an ellipsis', (tester) async {
    await tester.pumpWidget(_host(_badge(_long), still: true));
    expect(find.byKey(const ValueKey('gift_badge_marquee')), findsNothing);
    expect(find.descendant(of: find.byType(GiftEventBadge), matching: find.byType(FittedBox)), findsNothing);
    final t = tester.widget<Text>(find.text(_long));
    expect(t.overflow, TextOverflow.ellipsis);
    expect(t.style!.fontSize, greaterThanOrEqualTo(AppText.minSize.sp - 0.001), reason: 'never under the kit minimum');
    final badge = tester.getRect(find.byType(GiftEventBadge));
    final before = tester.getRect(find.text(_long));
    expect(before.right, lessThanOrEqualTo(badge.right + 0.5), reason: 'inside the badge');
    await tester.pump(const Duration(seconds: 5));
    expect(tester.getRect(find.text(_long)), before, reason: 'no motion');
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion with a bigger style: it shrinks to fit but never under the kit minimum, and ellipsis past that', (tester) async {
    final big = TextStyle(fontSize: 20.sp);
    Widget label(String text) => SizedBox(width: 100, child: GiftBadgeLabel(text: text, style: big));

    await tester.pumpWidget(_host(label('Weekly'), still: true));
    var fitted = find.descendant(of: find.byType(GiftBadgeLabel), matching: find.byType(FittedBox));
    expect(fitted, findsOneWidget, reason: 'needs 100/120: well over 12/20, so it only scales');
    expect(tester.getRect(find.text('Weekly')).width, lessThanOrEqualTo(100.5));

    await tester.pumpWidget(_host(label('Weekly Star of the whole month, all of it'), still: true));
    fitted = find.descendant(of: find.byType(GiftBadgeLabel), matching: find.byType(FittedBox));
    expect(fitted, findsNothing, reason: 'would need less than 12/20 of the size');
    final t = tester.widget<Text>(find.text('Weekly Star of the whole month, all of it'));
    expect(t.overflow, TextOverflow.ellipsis);
    expect(t.style!.fontSize, greaterThanOrEqualTo(AppText.minSize.sp - 0.001));
  });

  testWidgets('it repeats: two whole cycles, the walk starts again after it came back', (tester) async {
    await tester.pumpWidget(_host(_badge(_long)));
    final marquee = find.byKey(const ValueKey('gift_badge_marquee'));
    Rect text() => tester.getRect(find.descendant(of: marquee, matching: find.byType(Text)));
    final box = tester.getRect(marquee);

    Future<void> oneCycle() async {
      var reached = false;
      for (var i = 0; i < 200 && !reached; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        reached = text().right <= box.right + 1;
      }
      expect(reached, isTrue);
      var back = false;
      for (var i = 0; i < 200 && !back; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        back = _dx(tester) > -0.5;
      }
      expect(back, isTrue);
    }

    await oneCycle();
    await oneCycle();
    expect(tester.hasRunningAnimations, isTrue, reason: 'still running after two cycles');
  });

  testWidgets('the walking text never leaves the badge: it is clipped to it, at every moment of the walk', (tester) async {
    await tester.pumpWidget(_host(_badge(_long)));
    final badge = tester.getRect(find.byType(GiftEventBadge));
    final clip = find.descendant(of: find.byKey(const ValueKey('gift_badge_marquee')), matching: find.byType(ClipRect));
    expect(clip, findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      final r = tester.getRect(clip);
      expect(r.left, greaterThanOrEqualTo(badge.left - 0.5));
      expect(r.right, lessThanOrEqualTo(badge.right + 0.5));
    }
    final text = tester.getRect(find.descendant(of: find.byKey(const ValueKey('gift_badge_marquee')), matching: find.byType(Text)));
    expect(text.width, greaterThan(badge.width), reason: 'the text itself is wider than the badge, so only the clip keeps it inside');
  });

  testWidgets('a text scale above 1: the measure follows it, a name that fits at 1 walks at 2, and the end is still reached', (tester) async {
    await tester.pumpWidget(_host(_badge('Week')));
    expect(find.byKey(const ValueKey('gift_badge_marquee')), findsNothing, reason: 'fits at scale 1');

    await tester.pumpWidget(_host(_badge('Week'), scale: 2));
    final marquee = find.byKey(const ValueKey('gift_badge_marquee'));
    expect(marquee, findsOneWidget, reason: 'at scale 2 it no longer fits');
    final box = tester.getRect(marquee);
    var reached = false;
    for (var i = 0; i < 200 && !reached; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      reached = tester.getRect(find.descendant(of: marquee, matching: find.byType(Text))).right <= box.right + 1;
    }
    expect(reached, isTrue, reason: 'the whole scaled name is shown at the end of the walk');
  });

  testWidgets('only the long names own a controller; a sheet of short ones runs no animation', (tester) async {
    await tester.pumpWidget(_host(Column(children: [for (var i = 0; i < 6; i++) _badge('W$i')])));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_host(Column(children: [_badge('Week'), _badge(_long)])));
    expect(find.byKey(const ValueKey('gift_badge_marquee')), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('the colours stay the badge colours: the fill from the badge, the ink from its contrast', (tester) async {
    await tester.pumpWidget(_host(GiftEventBadge(badge: const GiftBadge(text: _long, color: '#112233'))));
    final box = tester.widget<Container>(find.descendant(of: find.byType(GiftEventBadge), matching: find.byType(Container)).first);
    expect((box.decoration as BoxDecoration).color, const Color(0xFF112233));
    final t = tester.widget<Text>(find.text(_long));
    expect(t.style!.color, giftBadgeInk(const Color(0xFF112233)));
  });
}
