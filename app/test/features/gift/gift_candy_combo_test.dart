import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_combo.dart';
import 'package:general/src/features/gift/domain/gift_combo_session.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/normal_candy.dart';
import 'package:percent_indicator/percent_indicator.dart';

/// The circle of the combo as the sender uses it: the press of Send opened it (the first tap), every tap on it is one more, the panel's
/// window (normal_delay_ms) decides when the batch leaves, and zero means each tap leaves at once.
void main() {
  tearDown(() => GiftCombo.applyFromJson({'normal_delay_ms': 1000, 'lucky_session_ms': 3000}));

  // the circle prints "Combo  n" as one rich text
  Finder count(int n) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().trimRight().endsWith(' $n'));

  late List<GiftComboBatch> started;
  late List<GiftComboBatch> sent;
  late int picked;
  var allow = true;

  Future<void> pumpCandy(WidgetTester tester) async {
    started = [];
    sent = [];
    picked = 1;
    allow = true;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder:
            (_, __) => MaterialApp(
              home: Scaffold(
                body: NormalCandy(
                  onStart: started.add,
                  onFlush: sent.add,
                  picked: () => picked,
                  accept: (add, open) => allow,
                  closesSheetAfterCombo: false,
                  gradientColors: const [Color(0xFFFFD700)],
                ),
              ),
            ),
      ),
    );
    await tester.pump(Duration.zero);
  }

  testWidgets('a window of 4 seconds: the ring opens at the first press and counts x2, x3 on each tap, restarting from the start', (tester) async {
    GiftCombo.applyFromJson({'normal_delay_ms': 4000, 'lucky_session_ms': 3000});
    await pumpCandy(tester);

    expect(started, hasLength(1), reason: 'the sender sees its own gift from the first press');
    expect(sent, isEmpty, reason: 'nothing goes to the server inside the window');
    expect(find.byType(CircularPercentIndicator), findsOneWidget);
    expect(count(1), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(count(2), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(count(3), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 3999));
    expect(sent, isEmpty, reason: 'each tap restarted the 4 s');
    await tester.pump(const Duration(milliseconds: 2));
    expect(sent, hasLength(1));
    expect(sent.single.units, 3);
    expect(sent.single.taps, 3);
    expect(started, hasLength(1), reason: 'drawn once for the whole batch');
    expect(sent.single.nonce, started.single.nonce);
  });

  testWidgets('a window of ZERO: the press sends at once and there is no ring; it is not turned into one second', (tester) async {
    GiftCombo.applyFromJson({'normal_delay_ms': 0, 'lucky_session_ms': 3000});
    await pumpCandy(tester);

    expect(started, hasLength(1));
    expect(sent, hasLength(1));
    expect(sent.single.units, 1);
    expect(find.byType(CircularPercentIndicator), findsNothing);
  });

  testWidgets('the count picked in the box (9) is the combo: a tap adds what is picked at that moment', (tester) async {
    GiftCombo.applyFromJson({'normal_delay_ms': 2000, 'lucky_session_ms': 3000});
    await pumpCandy(tester);
    picked = 9;
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2, milliseconds: 10));

    expect(sent.single.units, 10, reason: '1 from the press + 9 from the tap');
  });

  testWidgets('a tap the balance refuses is not counted and not sent', (tester) async {
    GiftCombo.applyFromJson({'normal_delay_ms': 2000, 'lucky_session_ms': 3000});
    await pumpCandy(tester);
    allow = false;
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(count(1), findsOneWidget, reason: 'the refused tap added nothing');
    await tester.pump(const Duration(seconds: 2, milliseconds: 10));

    expect(sent.single.units, 1);
  });

  testWidgets('the sheet closing sends what was tapped, once', (tester) async {
    GiftCombo.applyFromJson({'normal_delay_ms': 4000, 'lucky_session_ms': 3000});
    await pumpCandy(tester);
    await tester.tap(find.byType(InkWell));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));

    expect(sent, hasLength(1));
    expect(sent.single.units, 2);
  });
}
