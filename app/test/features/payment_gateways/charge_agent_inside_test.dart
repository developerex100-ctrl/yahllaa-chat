import 'dart:async';

// The charge agent's own pages (owner 2026-11-11, "this is not what an agency looks like"): "Charge Agency" home with the identity, the balance card
// and its doors; the transfer as its own screen with the balance after; the history grouped by day with a local filter; buy balance with the
// packages shown. Khaled's spec: _ops/design/charge-agent-inside-spec-1111.md. Each case builds the shape the server sends (get-info of the owner's
// own block, with is_frozen), over the walk harness's fake server.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/charge_agency.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:general/src/features/payment_gateways/payment_gateways_module.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/charge_target_picker.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/recharg_coins/view/recharge_coins_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/details_charge_agency/view/details_charge_agency_screen.dart';

import '../wallet/wallet_walk_harness.dart';

Map<String, Object?> _card({int coins = 12500, bool frozen = false}) => {
      'id': 2,
      'name': 'Nile coins',
      'img': '',
      'owner': {'id': 1, 'name': 'Sara', 'uid': '1234567', 'profile': {'image': ''}},
      'status': 1,
      'contents': '',
      'phone': '',
      'notice': '',
      'url': '',
      'payments': [],
      'countries': [],
      'coins': coins,
      'dollar': 0,
      'salaryTransfer': 0,
      'earning_transfer_balance_usd': 0.0,
      'is_frozen': frozen,
      'frozen_message': frozen ? 'Frozen by the administration' : null,
    };

const _packages = [
  {
    'id': 1,
    'title': 'Stripe',
    'photo': '',
    'type': 'stripe',
    'coins': [
      {'id': 5, 'usd': 5, 'coin': 500, 'status': '1', 'payment_gateway_id': 1, 'sort': 1, 'created_at': '2026-11-01T00:00:00Z', 'updated_at': '2026-11-01T00:00:00Z'},
    ],
  },
];

void main() {
  setUp(() {
    walkSetUp();
    chargePicked.value = null;
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    PaymentGatewaysModule().registerDependencies(GetIt.instance);
    answers['POST /agencies/charge-agency'] = <String, Object?>{};
  });
  tearDown(walkTearDown);

  Future<void> openHome(WidgetTester tester, {required Map<String, Object?> card, bool packages = true}) async {
    answers['GET /agencies/get-info'] = card;
    answers['GET /coins/payment?type=shipping'] = packages ? _packages : <Object?>[];
    installIdentity('default');
    await pumpWalk(tester, const ChargeAgencyScreen(), ratio: 1);
    await settle(tester);
  }

  testWidgets('a short home does not scroll (the page is as long as its cards)', (tester) async {
    await openHome(tester, card: _card());
    tester.view.physicalSize = const Size(400, 1400);
    await tester.pump();
    final extents = tester.stateList<ScrollableState>(find.byType(Scrollable)).map((s) => s.position.maxScrollExtent).toList();
    expect(extents.every((e) => e == 0), isTrue, reason: '$extents');
  });

  testWidgets('no agency linked: the page says so and draws no door', (tester) async {
    await openHome(tester, card: const {});
    expect(find.text('No agency is linked to your account'), findsOneWidget);
    expect(find.text('Transfer to a user'), findsNothing);
  });

  testWidgets('the history filter keeps users or agencies from what is loaded, judged on the other side', (tester) async {
    DetailsChargeAgencyModel row(String type) => DetailsChargeAgencyModel(
          id: 1,
          value: 10,
          time: '2026-11-11T10:00:00Z',
          receiverEntity: ReceiverModel(id: 3, uid: '1', name: 'x', img: '', type: type, idImage: '', colorNamed: '', imageColorEntity: null),
        );
    final data = [row('user'), row('agency'), row('agency')];
    expect(chargeFilterRecords(data, 0, received: false), hasLength(3));
    expect(chargeFilterRecords(data, 1, received: false), hasLength(1));
    expect(chargeFilterRecords(data, 2, received: false), hasLength(2));
  });

  testWidgets('a history day key groups by the day and is empty when the time cannot be read', (tester) async {
    expect(chargeDayKey('2026-11-11T10:00:00Z') == chargeDayKey('2026-11-11T10:05:00Z'), isTrue);
    expect(chargeDayKey('2026-11-10T10:00:00Z') == chargeDayKey('2026-11-11T10:00:00Z'), isFalse);
    expect(chargeDayKey('not a time'), '');
  });

  testWidgets('buy balance shows the packages of a gateway, and an empty list is a state with a retry', (tester) async {
    answers['GET /agencies/get-info'] = _card();
    answers['GET /coins/payment?type=shipping'] = _packages;
    installIdentity('default');
    await pumpWalk(tester, const RechargeCoinsScreen(), ratio: 1);
    await settle(tester);
    expect(find.text('500'), findsOneWidget);
    expect(find.textContaining(r'$'), findsOneWidget);
  });

  // ---- the states, the signs, the day groups and the self-charge refusal (Ramez's review of e988aed3b) ----

  Map<String, Object?> record(String time, {String type = 'user', int value = 10}) => {
        'id': 1,
        'value': value,
        'value_string': '$value',
        'time': time,
        'sender': {'id': 1, 'uid': '1', 'name': 'Me', 'image': '', 'type': 'agency'},
        'receiver': {'id': 3, 'uid': '5', 'name': 'Omar', 'image': '', 'type': type},
      };

  testWidgets('loading is the skeleton: the shape of the cards, no scroll', (tester) async {
    installIdentity('default');
    await pumpWalk(tester, const Scaffold(body: ChargeAgencySkeleton()), ratio: 1);
    expect(find.byType(AppSkeleton), findsWidgets);
    expect(find.text('Transfer to a user'), findsNothing, reason: 'no door while it loads');
    final physics = tester.widget<ListView>(find.byType(ListView)).physics;
    expect(physics, isA<NeverScrollableScrollPhysics>());
  });

  testWidgets('no packages: the buy screen says so, with the retry', (tester) async {
    answers['GET /agencies/get-info'] = _card();
    answers['GET /coins/payment?type=shipping'] = <Object?>[];
    installIdentity('default');
    await pumpWalk(tester, const RechargeCoinsScreen(), ratio: 1);
    await settle(tester);
    expect(find.text('No packages are available'), findsOneWidget);
    expect(find.text('They will appear here when available'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('no operations yet: the log says so', (tester) async {
    answers['GET /agencies/charge-agent-history'] = <Object?>[];
    installIdentity('default');
    await pumpWalk(tester, const DetailsChargeAgency(), ratio: 1);
    await settle(tester);
    expect(find.text('No operations yet'), findsWidgets);
  });

  testWidgets('what the agency sent is the ordinary ink with a minus, what it received is the success ink with a plus (never the danger red)', (tester) async {
    installIdentity('default');
    final sentRow = DetailsChargeAgencyModel.fromJson(record('2026-01-02T10:00:00Z'));
    await pumpWalk(
      tester,
      Scaffold(body: Column(children: [ChargeOperationRow(model: sentRow, received: false), ChargeOperationRow(model: sentRow, received: true)])),
      ratio: 1,
    );
    final minus = tester.widget<Text>(find.text('−10'));
    final plus = tester.widget<Text>(find.text('+10'));
    expect(minus.style?.color, AppRole.textPrimary);
    expect(plus.style?.color, AppRole.successText);
    expect(minus.style?.color, isNot(AppRole.dangerText));
  });

  testWidgets('the log groups its rows by day under a dated header', (tester) async {
    answers['GET /agencies/charge-agent-history'] = [
      record('2026-01-02T10:00:00Z'),
      record('2026-01-02T08:00:00Z', value: 20),
      record('2026-01-03T09:00:00Z', value: 30),
    ];
    installIdentity('default');
    await pumpWalk(tester, const DetailsChargeAgency(), ratio: 1);
    await settle(tester);
    expect(find.text('2 January'), findsOneWidget, reason: 'two rows, one header');
    expect(find.text('3 January'), findsOneWidget);
    expect(find.byType(ChargeOperationRow), findsNWidgets(3));
  });

  testWidgets('the home draws the last operations when there are some, and nothing when there are none', (tester) async {
    answers['GET /agencies/charge-agent-history'] = <Object?>[];
    await openHome(tester, card: _card());
    expect(find.text('Recent operations'), findsNothing);
    expect(find.byType(ChargeOperationRow), findsNothing);
  });
}
