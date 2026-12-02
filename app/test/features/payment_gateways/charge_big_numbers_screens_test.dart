// The screens that show a package or the agency's dollars, with a package of 100 billion and one of 9e15 (owner's rule 2026-11-16): the buy screen at 360
// in Arabic and in English draws every figure on one line without an overflow, the packages block of the wallet writes the coins and the dollars the
// way they were sent, and the dollars the agency has keep their cents when a part is taken off.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/charge_agency.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:general/src/features/payment_gateways/payment_gateways_module.dart';
import 'package:general/src/features/payment_gateways/presentation/bloc/fetch_coins/fetch_coins_bloc.dart';
import 'package:general/src/features/payment_gateways/presentation/bloc/fetch_coins/fetch_coins_event.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/recharg_coins/view/recharge_coins_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/gateway_packages_section.dart';
import 'package:get_it/get_it.dart';

import '../wallet/wallet_walk_harness.dart';

const _card = {
  'id': 2,
  'name': 'Nile coins',
  'img': '',
  'owner': {'id': 1, 'name': 'Sara', 'uid': '1234567', 'profile': {'image': ''}},
  'status': 1,
  'contents': '',
  'phone': '',
  'notice': '',
  'url': '',
  'coins': 100000000000,
  'dollar': 0,
  'salaryTransfer': 0,
  'earning_transfer_balance_usd': 0.0,
  'is_frozen': false,
};

const _bigPackages = [
  {
    'id': 1,
    'title': 'Stripe',
    'photo': '',
    'type': 'stripe',
    'coins': [
      {'id': 5, 'usd': 5, 'coin': 100000000000, 'status': '1', 'payment_gateway_id': 1, 'sort': 1, 'created_at': '2026-11-01T00:00:00Z', 'updated_at': '2026-11-01T00:00:00Z'},
      {'id': 6, 'usd': 12.5, 'coin': 9000000000000000, 'status': '1', 'payment_gateway_id': 1, 'sort': 2, 'created_at': '2026-11-01T00:00:00Z', 'updated_at': '2026-11-01T00:00:00Z'},
    ],
  },
];

void main() {
  setUp(() {
    walkSetUp();
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    PaymentGatewaysModule().registerDependencies(GetIt.instance);
    answers['GET /agencies/get-info'] = _card;
    answers['GET /coins/payment?type=shipping'] = _bigPackages;
    answers['GET /coins/payment'] = _bigPackages;
    answers['GET /coins/payment?type=user'] = _bigPackages;
  });
  tearDown(walkTearDown);

  for (final rtl in [false, true]) {
    testWidgets('the buy screen at 360 ${rtl ? 'in Arabic' : 'in English'} draws a 100 billion and a 9e15 package on one line, with the price as sent', (tester) async {
      installIdentity('default');
      await pumpWalk(tester, const RechargeCoinsScreen(), ratio: 1, rtl: rtl);
      tester.view.physicalSize = const Size(360, 800);
      await settle(tester);

      expect(tester.takeException(), isNull, reason: 'no overflow at 360');
      expect(find.text('100,000,000,000'), findsWidgets);
      expect(find.text('9,000,000,000,000,000'), findsOneWidget);
      expect(find.text('5 \$'), findsOneWidget);
      expect(find.textContaining('5.0'), findsNothing, reason: 'a whole price is not written with a fraction');
      expect(find.text('12.5 \$'), findsOneWidget);
      final figure = find.ancestor(of: find.text('9,000,000,000,000,000'), matching: find.byType(FittedBox));
      expect(figure, findsWidgets);
      expect(tester.widget<FittedBox>(figure.first).fit, BoxFit.scaleDown, reason: 'scaled down to the width, never cut nor left as it is');
    });
  }

  testWidgets('the packages block of the wallet writes the coins and the dollars the way they were sent', (tester) async {
    installIdentity('default');
    await pumpWalk(tester, const Scaffold(body: SingleChildScrollView(child: GatewayPackagesSection())), ratio: 1);
    di<FetchCoinsBloc>().add(const FetchCoinsEvent());
    await settle(tester);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byType(ExpansionTile).first);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);

    expect(find.text('100,000,000,000'), findsOneWidget);
    expect(find.text('9,000,000,000,000,000'), findsOneWidget);
    expect(find.text('5 \$'), findsOneWidget);
    expect(find.text('12.5 \$'), findsOneWidget);
    expect(find.textContaining('5.0'), findsNothing);
  });

  test('what is taken off the agency dollars keeps its cents, and a part of a dollar is never floored', () async {
    final bloc = GetChargeAgencyBloc(getAgencyInfoUC: _NoUc());
    // ignore: invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(data: const ChargeAgencyInfoEntity(id: 1, usd: 10.75)));

    bloc.add(const ChargeAgencyEditDollarsLocallyEvent(dollarsValue: 0.5));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.data?.usd, 10.25);
    await bloc.close();
  });
}

class _NoUc implements GetAgencyInfoUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}
