// Owner's rule 2026-11-16: every coin figure holds 9e15 (a buyer who sets $1 = 50,000,000 coins reaches 100 billion at once). The charge agency
// screens read a figure the server sends as a plain decimal ("100000000000.00") or in E-notation (1.0E+11) without a throw, count in whole int64,
// draw it in one line at 360, and take an amount of up to 16 digits.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/data/model/charge_agency_info_model.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/charge_picker_parts.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/widgets/charge_agency_widgets.dart';

Widget _host(Widget child, {double width = 360}) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 800)),
          child: Scaffold(body: SingleChildScrollView(child: Align(alignment: Alignment.topCenter, child: SizedBox(width: width - 40, child: child)))),
        ),
      ),
    );

void main() {
  group('the amount an agent types', () {
    test('100 billion and 9e15 are valid, one more is not', () {
      expect(chargeAmountValid('100000000000'), isTrue);
      expect(chargeAmountValid('9000000000000000'), isTrue);
      expect(chargeAmountValid('9000000000000001'), isFalse, reason: 'past the ceiling');
      expect(chargeAmountValid('99999999999999999'), isFalse, reason: 'seventeen digits');
    });

    test('a fraction, an exponent, a sign and a leading zero are not whole coin counts', () {
      for (final bad in ['1.5', '1.0E+11', '1e11', '-5', '+5', '0', '012', '', ' ', 'abc']) {
        expect(chargeAmountValid(bad), isFalse, reason: '[$bad]');
      }
    });

    test('it is read as a whole int64 in every way the server and the keyboard write it', () {
      expect(AppNum.toInt64OrNull('100000000000'), 100000000000);
      expect(AppNum.toInt64OrNull('100000000000.00'), 100000000000);
      expect(AppNum.toInt64OrNull('1.0E+11'), 100000000000);
      expect(AppNum.toInt64OrNull('9000000000000000'), 9000000000000000);
    });
  });

  group('what the card reads', () {
    test('coins and usd come as an int, a decimal string or E-notation and read the same figure', () {
      for (final coins in [100000000000, '100000000000', '100000000000.00', 1.0E+11, '1.0E+11']) {
        final card = ChargeAgencyInfoModel.fromJson({'id': 1, 'coins': coins});
        expect(card.coins, 100000000000, reason: '$coins');
      }
      final card = ChargeAgencyInfoModel.fromJson({'id': 1, 'salaryTransfer': '12.5'});
      expect(card.usd, 12.5, reason: 'dollars keep their cents');
      expect(ChargeAgencyInfoModel.fromJson({'id': 1, 'salaryTransfer': 100000000000}).usd, 100000000000.0);
    });
  });

  group('what the screens draw', () {
    test('a coin figure is grouped in whole digits at 100 billion and at 9e15', () {
      expect(chargeCoinText(100000000000), '100,000,000,000');
      expect(chargeCoinText(9000000000000000), '9,000,000,000,000,000');
      expect(chargeCoinText(0), '0');
    });

    testWidgets('the amount section keeps the left-over of 100 billion exact', (tester) async {
      final controller = TextEditingController(text: '100000000000');
      await tester.pumpWidget(_host(ChargeAmountSection(controller: controller, balance: 250000000000)));
      await tester.pumpAndSettle();
      expect(find.text('150,000,000,000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the balance of 9e15 stays on one line at 360 in the big style', (tester) async {
      await tester.pumpWidget(_host(const ChargeCoinAmount(value: 9000000000000000, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800), coinSize: 38)));
      await tester.pumpAndSettle();
      expect(find.text('9Q'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'no overflow');
      expect(tester.getSize(find.byType(ChargeCoinAmount)).width, lessThanOrEqualTo(320));
      final paragraph = tester.renderObject<RenderParagraph>(find.text('9Q'));
      expect(paragraph.didExceedMaxLines, isFalse, reason: 'the whole figure is drawn, scaled to fit, never cut with dots');
    });
  });
}
