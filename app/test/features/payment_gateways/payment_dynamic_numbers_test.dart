// Dynamic numbers in the payment screens (owner 11-19, Salim 11-20): a balance, a list or a record is whole below 100,000 and short from it, CUT and never
// rounded up (money is never shown as more than it is); what the user agrees to pay, send or receive stays whole.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_format.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_widgets.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/widgets/charge_agency_widgets.dart';

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: child))),
    );

void main() {
  group('moneyFigure (lists and records)', () {
    test('below 100,000 it is the whole form with cents, as moneyText', () {
      expect(moneyFigure('99999.99'), '\$99,999.99');
      expect(moneyFigure('450'), '\$450.00');
      expect(moneyFigure('5000.0000'), '\$5,000.00');
    });

    test('from 100,000 it is short and cut: 999,999.99 is 999.9K, never 1M', () {
      expect(moneyFigure('100000.00'), '\$100K');
      expect(moneyFigure('999999.99'), '\$999.9K');
      expect(moneyFigure('5964575.50'), '\$5.9M');
      expect(moneyFigure('9000000000000000.50'), '\$9Q');
    });

    test('moneyText stays whole for the figures the user agrees to', () {
      expect(moneyText('999999.99'), '\$999,999.99');
      expect(moneyText('9000000000000000.50'), '\$9,000,000,000,000,000.50');
    });
  });

  group('charge agency coins', () {
    test('chargeCoinShort is whole below 100,000 and cut from it; chargeCoinText is always whole', () {
      expect(chargeCoinShort(99999), '99,999');
      expect(chargeCoinShort(100000), '100K');
      expect(chargeCoinShort(999999), '999.9K');
      expect(chargeCoinShort(5964575), '5.9M');
      expect(chargeCoinText(999999), '999,999');
      expect(chargeCoinText(5964575), '5,964,575');
    });
  });

  group('CoinAmount', () {
    testWidgets('whole by default, short and cut with short: true', (tester) async {
      await tester.pumpWidget(_host(const Column(children: [CoinAmount('999999'), CoinAmount('999999', short: true), CoinAmount('99999', short: true)])));
      await tester.pump();
      expect(find.text('999,999'), findsOneWidget, reason: 'the default is the whole figure');
      expect(find.text('999.9K'), findsOneWidget, reason: 'short and cut, not 1M');
      expect(find.text('99,999'), findsOneWidget, reason: 'below 100,000 short is still whole');
    });
  });

  group('PriceLine', () {
    testWidgets('a list price is short from 100,000; the default is whole', (tester) async {
      await tester.pumpWidget(_host(const Column(children: [PriceLine(usd: '999999.99', usdDue: '999999.99'), PriceLine(usd: '999999.99', usdDue: '999999.99', short: true)])));
      await tester.pump();
      expect(find.text('\$999,999.99'), findsOneWidget);
      expect(find.text('\$999.9K'), findsOneWidget);
    });
  });
}
