// The transfer from one ID field (owner 2026-11-18): the server says what the typed ID is (the agent himself, a person by UID, a charging agency), a person or an agency
// gets coins of the agency (the agent himself too: owner 2026-11-21, this wallet spends its own coins only), and an ID that is two things shows two cards to choose from.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_strings.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/transfer_screen.dart';

class _Gateway implements AgencyWalletGateway {
  Map<String, List<ResolveMatch>> answers = {};
  String balance = '1000000';
  bool failSend = false;
  Object? failWith;
  Completer<void>? hold;
  final List<String> keys = [];
  final List<String> resolved = [];
  final List<({ResolveKind kind, String ref, String amount})> transfers = [];

  @override
  Future<WithdrawOverview> withdrawOverview() async => WithdrawOverview(available: '1', held: '0', rate: '1000', balance: balance);

  @override
  Future<List<ResolveMatch>> resolve(String typed) async {
    resolved.add(typed);
    return answers[typed] ?? const [];
  }

  @override
  Future<void> transferCoins({required ResolveKind kind, required String ref, required String amount, required String idempotencyKey}) async {
    keys.add(idempotencyKey);
    await hold?.future;
    final fail = failWith;
    if (fail != null) {
      failWith = null;
      throw fail;
    }
    if (failSend) {
      throw DioException(requestOptions: RequestOptions(path: 'x'), response: Response<dynamic>(requestOptions: RequestOptions(path: 'x'), statusCode: 400, data: {'message': 'balance not enough'}));
    }
    transfers.add((kind: kind, ref: ref, amount: amount));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

const _person = ResolveMatch(kind: ResolveKind.user, name: 'Ahmed', image: '', ref: '41');
const _agency = ResolveMatch(kind: ResolveKind.agency, name: 'QA agency', image: '', ref: '7');
const _me = ResolveMatch(kind: ResolveKind.self, name: 'Me', image: '', ref: '3');

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(data: const MediaQueryData(size: Size(360, 2600)), child: child),
      ),
    );

void main() {
  late _Gateway gateway;

  setUp(() => gateway = _Gateway());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(TransferScreen(gateway: gateway, resolveDelay: Duration.zero)));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String id) async {
    await tester.enterText(find.byKey(const ValueKey('transfer_id')), id);
    await tester.pumpAndSettle();
  }

  AppButton send(WidgetTester tester) => tester.widget<AppButton>(find.byKey(const ValueKey('transfer_send')));

  testWidgets('a person is found by what was typed and gets coins of the agency, by the key the server gave', (tester) async {
    gateway.answers['7000123'] = [_person];
    await open(tester);

    await type(tester, '7000123');
    expect(find.text('Ahmed'), findsOneWidget);
    expect(find.byType(UserImage), findsOneWidget, reason: 'a person is a circle');

    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '5000');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();

    expect(gateway.transfers, [(kind: ResolveKind.user, ref: '41', amount: '5000')]);
  });

  testWidgets('the id field takes letters (a special id), is left to the keyboard as typed, and is resolved exactly as typed', (tester) async {
    gateway.answers['AB12cd'] = [_person];
    await open(tester);

    final f = tester.widget<EditableText>(find.descendant(of: find.byKey(const ValueKey('transfer_id')), matching: find.byType(EditableText)));
    expect(f.keyboardType, TextInputType.visiblePassword);
    expect(f.autocorrect, isFalse);
    expect(f.enableSuggestions, isFalse);

    await type(tester, 'AB12cd');

    expect(gateway.resolved, ['AB12cd']);
    expect(find.text('Ahmed'), findsOneWidget);
  });

  testWidgets('an agency is a square and is sent to as an agency', (tester) async {
    gateway.answers['7'] = [_agency];
    await open(tester);

    await type(tester, '7');
    expect(find.byType(EntityImage), findsOneWidget, reason: 'an agency is a square');
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '100');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();

    expect(gateway.transfers.single.kind, ResolveKind.agency);
    expect(gateway.transfers.single.ref, '7');
  });

  testWidgets('an ID that is two things shows two cards, and nothing can be sent until one is chosen', (tester) async {
    gateway.answers['7'] = [_person, _agency];
    await open(tester);

    await type(tester, '7');
    expect(find.text(AgencyWalletStrings.chooseWho), findsOneWidget);
    expect(find.byKey(const ValueKey('transfer_match_user')), findsOneWidget);
    expect(find.byKey(const ValueKey('transfer_match_agency')), findsOneWidget);
    expect(find.byKey(const ValueKey('transfer_send')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('transfer_match_agency')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();

    expect(gateway.transfers.single.kind, ResolveKind.agency, reason: 'the one that was chosen');
  });

  testWidgets('more than the balance is said and cannot be sent, compared as text up to 9e15; nothing found says so', (tester) async {
    gateway.balance = '9000000000000000';
    gateway.answers['41'] = [_person];
    await open(tester);

    await type(tester, '999');
    expect(find.text(AgencyWalletStrings.nothingFound), findsOneWidget, reason: 'the field says it');

    await type(tester, '41');
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '9000000000000001');
    await tester.pumpAndSettle();
    expect(find.text(AgencyWalletStrings.amountExceedsAvailable), findsOneWidget);
    expect(send(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '9000000000000000');
    await tester.pumpAndSettle();
    expect(send(tester).onPressed, isNotNull);
  });

  testWidgets('the agent himself gets coins of the agency like anyone: the coins field, the agency balance, a transfer of coins', (tester) async {
    gateway.answers['3000'] = [_me];
    await open(tester);

    await type(tester, '3000');
    expect(find.byKey(const ValueKey('transfer_banner_agency')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '5000');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();

    expect(gateway.transfers, [(kind: ResolveKind.self, ref: '3', amount: '5000')], reason: 'the agency coins, never his dollars');
  });

  testWidgets('the agent himself cannot send more than the agency holds, nor a fraction', (tester) async {
    gateway.balance = '100';
    gateway.answers['3000'] = [_me];
    await open(tester);
    await type(tester, '3000');

    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '101');
    await tester.pumpAndSettle();
    expect(find.text(AgencyWalletStrings.amountExceedsAvailable), findsOneWidget);
    expect(send(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '50.5');
    await tester.pumpAndSettle();
    expect(send(tester).onPressed, isNull, reason: 'coins are whole: the old dollar field took 50.5');
  });

  testWidgets('a frozen agency cannot be sent to; a refused transfer shows the server\'s sentence and keeps the screen', (tester) async {
    gateway.answers['8'] = [const ResolveMatch(kind: ResolveKind.agency, name: 'Frozen agency', image: '', ref: '8', frozen: true)];
    gateway.answers['41'] = [_person];
    gateway.failSend = true;
    await open(tester);

    await type(tester, '8');
    expect(find.byKey(const ValueKey('transfer_frozen')), findsOneWidget);
    expect(send(tester).onPressed, isNull);

    await type(tester, '41');
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('transfer_send')), findsOneWidget, reason: 'still here');
    expect(find.text('balance not enough'), findsOneWidget);
  });

  Future<void> fillAndSend(WidgetTester tester, {required String id, required String amount}) async {
    await type(tester, id);
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), amount);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pump();
  }

  DioException status(int code) => DioException(
        requestOptions: RequestOptions(path: 'x'),
        response: Response<dynamic>(requestOptions: RequestOptions(path: 'x'), statusCode: code, data: {'message': 'no'}),
        type: DioExceptionType.badResponse,
      );

  testWidgets('a retry after a lost answer sends the same key; a changed amount, or a final refusal, a new one', (tester) async {
    gateway.answers['41'] = [_person];
    gateway.failWith = DioException(requestOptions: RequestOptions(path: 'x'), type: DioExceptionType.connectionError);
    await open(tester);

    await fillAndSend(tester, id: '41', amount: '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();
    expect(gateway.keys, hasLength(2));
    expect(gateway.keys[1], gateway.keys[0], reason: 'the same press of the same transfer');
  });

  testWidgets('a final 4xx renews the key', (tester) async {
    gateway.answers['41'] = [_person];
    gateway.failWith = status(422);
    await open(tester);

    await fillAndSend(tester, id: '41', amount: '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();
    expect(gateway.keys[1], isNot(gateway.keys[0]), reason: 'the refusal was an answer');
  });

  testWidgets('a changed amount after a lost answer is another transfer, so another key', (tester) async {
    gateway.answers['41'] = [_person];
    gateway.failWith = DioException(requestOptions: RequestOptions(path: 'x'), type: DioExceptionType.receiveTimeout);
    await open(tester);
    await fillAndSend(tester, id: '41', amount: '10');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '11');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_send')));
    await tester.pumpAndSettle();
    expect(gateway.keys[1], isNot(gateway.keys[0]), reason: 'another amount is another transfer');
  });

  testWidgets('two quick presses send one request', (tester) async {
    gateway.answers['41'] = [_person];
    gateway.hold = Completer<void>();
    await open(tester);

    await type(tester, '41');
    await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '10');
    await tester.pumpAndSettle();
    final press = send(tester).onPressed!;
    press();
    press();
    await tester.pump();
    expect(gateway.keys, hasLength(1), reason: 'the second press came before the answer of the first');
    gateway.hold!.complete();
    await tester.pumpAndSettle();
    expect(gateway.keys, hasLength(1));
  });

  testWidgets('odd input is not even asked of the server', (tester) async {
    await open(tester);

    await type(tester, '12 34');
    await type(tester, "1'; DROP");
    await type(tester, '');

    expect(gateway.resolved, isEmpty);
  });
}
