import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:text_scroll/text_scroll.dart';

// The name sits over the frame's ribbon, so it rides on a dark
// translucent pill that hugs the text and never outgrows the seat.
Future<void> _pump(WidgetTester tester, String name, double maxWidth) {
  return tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SeatNamePill(
          name: name,
          style: const TextStyle(fontSize: 10, color: Colors.white),
          maxWidth: maxWidth,
          textDirection: TextDirection.ltr,
        ),
      ),
    ),
  );
}

Finder get _pill => find.descendant(
  of: find.byType(SeatNamePill),
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        (w.decoration as ShapeDecoration).color == SeatNamePill.fill,
  ),
);

void main() {
  testWidgets('short name: dark translucent pill hugging the text', (
    tester,
  ) async {
    await _pump(tester, 'Ann', 100);
    final deco =
        tester.widget<DecoratedBox>(_pill).decoration as ShapeDecoration;
    expect(deco.shape, isA<StadiumBorder>());
    expect(deco.color!.a, inExclusiveRange(0.2, 0.7), reason: 'translucent');
    expect(deco.color!.computeLuminance(), lessThan(0.05), reason: 'dark');
    expect(tester.getSize(_pill).width, lessThan(60), reason: 'hugs the text');
    final pill = tester.getRect(_pill);
    final text = tester.getRect(find.byType(TextScroll));
    expect(pill.left, lessThan(text.left));
    expect(pill.right, greaterThan(text.right));
    expect(pill.top, lessThanOrEqualTo(text.top));
    expect(pill.bottom, greaterThanOrEqualTo(text.bottom));
    expect(
      pill.center.dx,
      closeTo(tester.getCenter(find.byType(Center).first).dx, 0.5),
    );
  });

  testWidgets('long name: pill capped at the seat width', (tester) async {
    await _pump(tester, 'Abdelrahman Mohamed The Very Long Name', 80);
    expect(tester.getSize(_pill).width, lessThanOrEqualTo(80.0 + 0.01));
    expect(tester.takeException(), isNull);
  });
}
