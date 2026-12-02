// The withdrawal of a charging agency (owner 2026-11-18): what can be asked for, the method with its limits and its details, the quote of the server, and the request
// that holds the coins. The screen writes what the server says: it prices nothing; here the gateway is a fake that records what it was asked.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_strings.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/withdraw_screens.dart';

class _Gateway implements AgencyWalletGateway {
  String available = '10000000';
  String held = '0';
  bool quoteFails = false;
  Object? failWith;
  Completer<void>? hold;
  final List<String> keys = [];
  final List<({String coins, int methodId})> quotes = [];
  final List<({String coins, int methodId, Map<int, String> fields, String expectedNet})> sent = [];
  List<WithdrawRequest> requests = const [];

  @override
  Future<WithdrawOverview> withdrawOverview() async => WithdrawOverview(available: available, held: held, rate: '1000');

  @override
  Future<List<WithdrawMethod>> withdrawMethods() async => const [
        WithdrawMethod(
          id: 3,
          name: 'Bank Two',
          image: null,
          feePercent: '10.00',
          minAmount: '5.00',
          maxAmount: null,
          instructions: '',
          fields: [WithdrawField(id: 9, name: 'Account number', type: 'number', required: true)],
        ),
      ];

  @override
  Future<WithdrawQuote> quote({required String coins, required int methodId}) async {
    quotes.add((coins: coins, methodId: methodId));
    if (quoteFails) {
      throw DioException(requestOptions: RequestOptions(path: 'x'), response: Response<dynamic>(requestOptions: RequestOptions(path: 'x'), statusCode: 422, data: {'message': 'The minimum is 5.00 USD.'}));
    }
    return WithdrawQuote(coins: coins, usd: '5000.0000', feePercent: '10.00', fee: '500.0000', net: '4500.0000');
  }

  @override
  Future<WithdrawRequest> sendWithdraw({required String coins, required int methodId, required Map<int, String> fields, required String expectedNet, required String idempotencyKey}) async {
    keys.add(idempotencyKey);
    await hold?.future;
    final fail = failWith;
    if (fail != null) {
      failWith = null;
      throw fail;
    }
    sent.add((coins: coins, methodId: methodId, fields: fields, expectedNet: expectedNet));
    return WithdrawRequest(id: 1, method: 'Bank Two', coins: coins, usd: '5000.00', fee: '500.00', net: '4500.00', status: RequestStatus.pending, createdAt: '2026-11-18 10:00');
  }

  @override
  Future<List<WithdrawRequest>> withdrawRequests() async => requests;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(data: const MediaQueryData(size: Size(360, 2600)), child: child),
      ),
    );

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  late _Gateway gateway;

  setUp(() => gateway = _Gateway());

  Future<void> open(WidgetTester tester) async {
    _tall(tester);
    await tester.pumpWidget(_host(WithdrawScreen(gateway: gateway, quoteDelay: Duration.zero)));
    await tester.pumpAndSettle();
  }

  Future<void> chooseAndType(WidgetTester tester, String coins) async {
    await tester.tap(find.byKey(const ValueKey('withdraw_method_3')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('withdraw_coins')), coins);
    await tester.pumpAndSettle();
  }

  testWidgets('the screen shows what can be asked for, in coins, and the methods with their limits', (tester) async {
    gateway.held = '2000';
    await open(tester);

    expect(find.text(AppNum.adaptive('10000000', floor: true)), findsOneWidget, reason: 'the balance is short from 100,000 (10M)');
    expect(find.text(AppNum.full('2000')), findsOneWidget, reason: 'what is held for open requests');
    expect(find.text('Bank Two'), findsOneWidget);
  });

  testWidgets('the quote is the server\'s: coins asked, then the dollars, the commission and the net it answered; the button wakes only with a quote', (tester) async {
    await open(tester);
    expect(tester.widget<AppButton>(find.byKey(const ValueKey('withdraw_send'))).onPressed, isNull);

    await chooseAndType(tester, '5000000');

    expect(gateway.quotes, [(coins: '5000000', methodId: 3)]);
    expect(find.byKey(const ValueKey('withdraw_quote')), findsOneWidget);
    expect(find.text('\$4,500.00'), findsOneWidget, reason: 'thousands grouped, two decimals');
    expect(find.text('\$500.00'), findsOneWidget);
    expect(tester.widget<AppButton>(find.byKey(const ValueKey('withdraw_send'))).onPressed, isNotNull);
  });

  testWidgets('the request carries the quoted coins, the method, the details typed and the net the agent confirmed', (tester) async {
    await open(tester);
    await chooseAndType(tester, '5000000');
    await tester.enterText(find.byKey(const ValueKey('withdraw_field_9')), '12345');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('withdraw_send')));
    await tester.pumpAndSettle();

    expect(gateway.sent, hasLength(1));
    expect(gateway.sent.single.coins, '5000000');
    expect(gateway.sent.single.methodId, 3);
    expect(gateway.sent.single.fields, {9: '12345'});
    expect(gateway.sent.single.expectedNet, '4500.0000');
    expect(find.text(AgencyWalletStrings.requestPendingStep), findsOneWidget, reason: 'the state of the request: waiting for the admin');
  });

  Future<void> fillAndSend(WidgetTester tester) async {
    await chooseAndType(tester, '5000000');
    await tester.enterText(find.byKey(const ValueKey('withdraw_field_9')), '12345');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('withdraw_send')));
    await tester.pump();
  }

  testWidgets('a retry after a lost answer sends the same key; a final refusal renews it', (tester) async {
    await open(tester);
    gateway.failWith = DioException(requestOptions: RequestOptions(path: 'x'), type: DioExceptionType.connectionError);
    await fillAndSend(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('withdraw_send')));
    await tester.pumpAndSettle();
    expect(gateway.keys, hasLength(2));
    expect(gateway.keys[1], gateway.keys[0], reason: 'the same press of the same request');
  });

  testWidgets('a final 4xx renews the key', (tester) async {
    await open(tester);
    gateway.failWith = DioException(
      requestOptions: RequestOptions(path: 'x'),
      response: Response<dynamic>(requestOptions: RequestOptions(path: 'x'), statusCode: 409, data: {'message': 'price moved'}),
      type: DioExceptionType.badResponse,
    );
    await fillAndSend(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('withdraw_send')));
    await tester.pumpAndSettle();
    expect(gateway.keys, hasLength(2));
    expect(gateway.keys[1], isNot(gateway.keys[0]));
  });

  testWidgets('two quick presses send one request', (tester) async {
    await open(tester);
    gateway.hold = Completer<void>();
    await chooseAndType(tester, '5000000');
    await tester.enterText(find.byKey(const ValueKey('withdraw_field_9')), '12345');
    await tester.pumpAndSettle();
    final press = tester.widget<AppButton>(find.byKey(const ValueKey('withdraw_send'))).onPressed!;
    press();
    press();
    await tester.pump();
    expect(gateway.keys, hasLength(1), reason: 'the second press came before the answer of the first');
    gateway.hold!.complete();
    await tester.pumpAndSettle();
    expect(gateway.keys, hasLength(1));
  });

  testWidgets('a required detail that is empty stops the request and says which field', (tester) async {
    await open(tester);
    await chooseAndType(tester, '5000000');

    await tester.tap(find.byKey(const ValueKey('withdraw_send')));
    await tester.pumpAndSettle();

    expect(gateway.sent, isEmpty);
    expect(find.text(AgencyWalletStrings.fieldRequired), findsOneWidget);
  });

  testWidgets('more than what is available is refused on the screen, compared as text up to 9e15, and no quote is asked', (tester) async {
    gateway.available = '9000000000000000';
    await open(tester);

    await chooseAndType(tester, '9000000000000001');

    expect(find.text(AgencyWalletStrings.amountExceedsAvailable), findsOneWidget);
    expect(find.byKey(const ValueKey('withdraw_quote')), findsNothing);
  });

  testWidgets('not a whole number of coins is said, and a quote the server refuses shows the server\'s own sentence', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('withdraw_method_3')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('withdraw_coins')), '0');
    await tester.pumpAndSettle();
    expect(find.text(AgencyWalletStrings.enterWholeCoins), findsOneWidget);
    expect(gateway.quotes, isEmpty);

    gateway.quoteFails = true;
    await tester.enterText(find.byKey(const ValueKey('withdraw_coins')), '100');
    await tester.pumpAndSettle();
    expect(find.text('The minimum is 5.00 USD.'), findsOneWidget);
    expect(tester.widget<AppButton>(find.byKey(const ValueKey('withdraw_send'))).onPressed, isNull);
  });

  testWidgets('a big withdrawal is short and cut in the list (wiring); the status screen writes what he receives whole', (tester) async {
    _tall(tester);
    gateway.requests = const [WithdrawRequest(id: 5, method: 'Bank Two', coins: '999999', usd: '999999.99', fee: '0', net: '999999.99', status: RequestStatus.rejected, createdAt: 'x')];
    await tester.pumpWidget(_host(WithdrawRequestsScreen(gateway: gateway)));
    await tester.pumpAndSettle();
    expect(find.text('999.9K'), findsOneWidget);
    expect(find.textContaining('\$999.9K'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('withdraw_request_5')));
    await tester.pumpAndSettle();
    expect(find.textContaining('\$999,999.99'), findsOneWidget, reason: 'the line "you receive" is whole');
  });

  testWidgets('my withdrawals lists each request with its state', (tester) async {
    _tall(tester);
    gateway.requests = const [WithdrawRequest(id: 4, method: 'Bank Two', coins: '1000', usd: '1', fee: '0', net: '1', status: RequestStatus.rejected, rejectReason: 'wrong account', createdAt: 'x')];
    await tester.pumpWidget(_host(WithdrawRequestsScreen(gateway: gateway)));
    await tester.pumpAndSettle();

    expect(find.text(AgencyWalletStrings.requestStatusRejected), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('withdraw_request_4')));
    await tester.pumpAndSettle();
    expect(find.text('wrong account'), findsOneWidget);
  });
}
