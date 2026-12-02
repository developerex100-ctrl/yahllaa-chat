import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/gift_session.dart';
import 'package:general/src/features/gift/presentation/view/component/gift_banners/sender_balance_banner.dart';

Widget _host(Widget child) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
);

Future<void> _show(WidgetTester tester, String price) async {
  await tester.pumpWidget(_host(SenderBalanceBanner(giftPrice: price)));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  test('the host header total is small in full and big shortened, through AppNum.adaptive', () {
    expect(giftTotalText(0), '0');
    expect(giftTotalText(1500), '1,500');
    expect(giftTotalText('99999'), '99,999');
    expect(giftTotalText(100000), '100K');
    expect(giftTotalText('1250000'), '1.3M');
    expect(giftTotalText(1000986508), '1B');
    for (final v in [0, 1500, 99999, 100000, 1250000, 1000986508]) {
      expect(giftTotalText(v), AppNum.adaptive(v));
    }
  });

  testWidgets('the sender balance banner writes a small balance in full', (tester) async {
    await _show(tester, '12500');
    expect(find.text('12,500'), findsOneWidget);
  });

  testWidgets('the sender balance is money: it is cut, never rounded up (999,950 is 999.9K, not 1M)', (tester) async {
    await _show(tester, '999950');
    expect(find.text('999.9K'), findsOneWidget);
    expect(find.text('1M'), findsNothing);
  });

  testWidgets('the sender balance banner shortens a big balance (cut, not rounded) and reads a grouped string', (tester) async {
    await _show(tester, '1250000');
    expect(find.text('1.2M'), findsOneWidget);
    await _show(tester, '100,000');
    expect(find.text('100K'), findsOneWidget);
  });
}
