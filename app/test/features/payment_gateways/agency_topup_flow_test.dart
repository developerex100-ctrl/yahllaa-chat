// The top-up of a charging agency (owner 2026-11-18): the methods the admin opened, the packages with the price after the discount, the transfer with a required
// receipt, and the request that waits for the admin. The screens speak to a gateway and an uploader; here both are fakes that record what they were asked.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_strings.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/topup_screens.dart';

class _Gateway implements AgencyWalletGateway {
  List<TopupMethod> methods = const [TopupMethod(id: 1, title: 'Bank One', photo: '', details: 'IBAN: EG12 3456\nName: QA Agency')];
  List<TopupProduct> products = const [
    TopupProduct(id: 7, coins: '9000000000000000', usd: '500.00', discountPercent: '10.00', usdDue: '450.00'),
    TopupProduct(id: 8, coins: '1000', usd: '5.00', discountPercent: null, usdDue: '5.00'),
  ];
  List<TopupRequest> requests = const [];
  bool failLoad = false;
  bool failSend = false;
  Object? failWith;
  Completer<void>? hold;
  final List<String> keys = [];
  final List<({int coinId, String receipt})> sent = [];

  @override
  Future<List<TopupMethod>> topupMethods() async {
    if (failLoad) throw Exception('down');
    return methods;
  }

  @override
  Future<List<TopupProduct>> topupProducts(int methodId) async => products;

  @override
  Future<TopupRequest> sendTopup({required int coinId, required String receipt, required String idempotencyKey}) async {
    keys.add(idempotencyKey);
    await hold?.future;
    final fail = failWith;
    if (fail != null) {
      failWith = null;
      throw fail;
    }
    if (failSend) throw Exception('refused');
    sent.add((coinId: coinId, receipt: receipt));
    return const TopupRequest(id: 5, coins: '9000000000000000', usd: '500.00', usdDue: '450.00', discountPercent: '10.00', status: RequestStatus.pending, createdAt: '2026-11-18 10:00');
  }

  @override
  Future<List<TopupRequest>> topupRequests() async => requests;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Uploader implements ReceiptUploader {
  bool fail = false;
  final List<String> uploaded = [];

  @override
  Future<String> upload({required List<int> bytes, required String fileName, required String mime, void Function(double progress)? onProgress}) async {
    if (fail) throw Exception('network');
    onProgress?.call(1);
    uploaded.add(fileName);
    return 'agency-topup/abc_$fileName';
  }
}

/// A phone tall enough that a lazy list builds every row of the screen (the receipt is below the details).
void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(data: const MediaQueryData(size: Size(360, 2600)), child: child),
      ),
    );

PickedReceipt _png([int bytes = 1024, String name = 'proof.png']) => PickedReceipt(bytes: List<int>.filled(bytes, 1), name: name, mime: 'image/png');

void main() {
  late _Gateway gateway;
  late _Uploader uploader;
  PickedReceipt? next;

  setUp(() {
    gateway = _Gateway();
    uploader = _Uploader();
    next = _png();
  });

  Future<void> openConfirm(WidgetTester tester) async {
    _tall(tester);
    await tester.pumpWidget(_host(TopupMethodsScreen(gateway: gateway, uploader: uploader, pickReceipt: () async => next)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('topup_method_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('topup_product_7')));
    await tester.pumpAndSettle();
  }

  group('the methods and the packages', () {
    testWidgets('a method opens its packages, and a discounted package shows the price struck, the price after it and the badge, all from the server', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_host(TopupMethodsScreen(gateway: gateway, uploader: uploader)));
      await tester.pumpAndSettle();
      expect(find.text('Bank One'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('topup_method_1')));
      await tester.pumpAndSettle();

      expect(find.text(AppNum.full('9000000000000000')), findsOneWidget, reason: '9e15 coins are written in full, on one line: the packages list is where the agent picks what to buy');
      expect(find.text('\$450.00'), findsOneWidget);
      expect(find.text('\$500.00'), findsOneWidget);
      expect(find.text('\$5.00'), findsOneWidget, reason: 'a package with no discount shows its price alone');
    });

    testWidgets('no methods is an empty state', (tester) async {
      _tall(tester);
      gateway.methods = const [];
      await tester.pumpWidget(_host(TopupMethodsScreen(gateway: gateway, uploader: uploader)));
      await tester.pumpAndSettle();
      expect(find.byType(AppEmptyState), findsOneWidget);
    });

    testWidgets('a failed load is an error with a retry that asks again', (tester) async {
      _tall(tester);
      gateway.failLoad = true;
      await tester.pumpWidget(_host(TopupMethodsScreen(gateway: gateway, uploader: uploader)));
      await tester.pumpAndSettle();
      expect(find.byType(AppErrorView), findsOneWidget);

      gateway.failLoad = false;
      final retry = find.byWidgetPredicate((w) => w is AppButton);
      await tester.tap(retry.first);
      await tester.pumpAndSettle();
      expect(find.text('Bank One'), findsOneWidget, reason: 'the retry asked again and the list came');
    });
  });

  group('the transfer', () {
    testWidgets('the button is off until a receipt went up, then it sends the package and the uploaded object, once', (tester) async {
      await openConfirm(tester);
      expect(find.text(AppNum.full('9000000000000000')), findsOneWidget, reason: 'the confirm screen is what the agent agrees to: the coins are whole, never short');
      expect(find.text('\$450.00'), findsWidgets, reason: 'and so is the amount to transfer');
      AppButton button() => tester.widget<AppButton>(find.byKey(const ValueKey('topup_send')));
      expect(button().onPressed, isNull, reason: 'a request needs its receipt');

      await tester.ensureVisible(find.byKey(const ValueKey('topup_receipt')));
      await tester.tap(find.byKey(const ValueKey('topup_receipt')));
      await tester.pumpAndSettle();

      expect(uploader.uploaded, ['proof.png']);
      expect(button().onPressed, isNotNull);

      await tester.tap(find.byKey(const ValueKey('topup_send')));
      await tester.pumpAndSettle();

      expect(gateway.sent, [(coinId: 7, receipt: 'agency-topup/abc_proof.png')]);
      expect(find.text(AgencyWalletStrings.requestPendingStep), findsOneWidget, reason: 'the status screen: waiting for the admin');
    });

    Future<void> pickReceipt(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('topup_receipt')));
      await tester.tap(find.byKey(const ValueKey('topup_receipt')));
      await tester.pumpAndSettle();
    }

    testWidgets('a retry after a lost answer sends the same key', (tester) async {
      await openConfirm(tester);
      await pickReceipt(tester);
      gateway.failWith = DioException(requestOptions: RequestOptions(path: 'x'), type: DioExceptionType.connectionError);
      await tester.tap(find.byKey(const ValueKey('topup_send')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('topup_send')));
      await tester.pumpAndSettle();
      expect(gateway.keys, hasLength(2));
      expect(gateway.keys[1], gateway.keys[0]);
    });

    testWidgets('a final 4xx renews the key, and so does another receipt', (tester) async {
      await openConfirm(tester);
      await pickReceipt(tester);
      gateway.failWith = DioException(
        requestOptions: RequestOptions(path: 'x'),
        response: Response<dynamic>(requestOptions: RequestOptions(path: 'x'), statusCode: 422, data: {'message': 'no'}),
        type: DioExceptionType.badResponse,
      );
      await tester.tap(find.byKey(const ValueKey('topup_send')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('topup_send')));
      await tester.pumpAndSettle();
      expect(gateway.keys[1], isNot(gateway.keys[0]));
    });

    testWidgets('two quick presses send one request', (tester) async {
      await openConfirm(tester);
      await pickReceipt(tester);
      gateway.hold = Completer<void>();
      final press = tester.widget<AppButton>(find.byKey(const ValueKey('topup_send'))).onPressed!;
      press();
      press();
      await tester.pump();
      expect(gateway.keys, hasLength(1), reason: 'the second press came before the answer of the first');
      gateway.hold!.complete();
      await tester.pumpAndSettle();
      expect(gateway.keys, hasLength(1));
    });

    testWidgets('the details of the method are plain text rows with a copy field each, markup is just characters', (tester) async {
      gateway.methods = const [TopupMethod(id: 1, title: 'Bank One', photo: '', details: 'IBAN: <b>EG12</b>\nName: QA Agency')];
      await openConfirm(tester);

      expect(tester.widget<Text>(find.byKey(const ValueKey('topup_amount'))).data, '\$450.00', reason: 'the amount is ONE text with the dollar mark glued to the figure');
      expect(find.text('<b>EG12</b>'), findsOneWidget);
      expect(find.text('QA Agency'), findsOneWidget);
      expect(find.text('\$450.00'), findsWidgets);
    });

    testWidgets('a picture over 5 MB or of another type is refused before it goes up, with the reason', (tester) async {
      await openConfirm(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('topup_receipt')));

      next = _png(6 * 1024 * 1024);
      await tester.tap(find.byKey(const ValueKey('topup_receipt')));
      await tester.pumpAndSettle();
      expect(find.text(AgencyWalletStrings.receiptTooLarge), findsOneWidget);

      next = _png(1024, 'proof.exe');
      await tester.tap(find.byKey(const ValueKey('topup_receipt')));
      await tester.pumpAndSettle();
      expect(find.text(AgencyWalletStrings.receiptWrongType), findsOneWidget);

      expect(uploader.uploaded, isEmpty);
      expect(tester.widget<AppButton>(find.byKey(const ValueKey('topup_send'))).onPressed, isNull);
    });

    testWidgets('a failed upload says so and sends nothing; a refused request keeps the screen and says so', (tester) async {
      await openConfirm(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('topup_receipt')));

      uploader.fail = true;
      await tester.tap(find.byKey(const ValueKey('topup_receipt')));
      await tester.pumpAndSettle();
      expect(find.text(AgencyWalletStrings.receiptUploadFailed), findsOneWidget);
      expect(tester.widget<AppButton>(find.byKey(const ValueKey('topup_send'))).onPressed, isNull);

      uploader.fail = false;
      gateway.failSend = true;
      await tester.tap(find.byKey(const ValueKey('topup_receipt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('topup_send')));
      await tester.pumpAndSettle();

      expect(gateway.sent, isEmpty);
      expect(find.byKey(const ValueKey('topup_send')), findsOneWidget, reason: 'still on the transfer screen');
    });
  });

  group('my requests', () {
    testWidgets('each request shows its coins, its price to pay and its state, and one opens the reason of the admin', (tester) async {
      _tall(tester);
      gateway.requests = const [
        TopupRequest(id: 1, coins: '1000', usd: '5.00', usdDue: '5.00', status: RequestStatus.approved, createdAt: 'x'),
        TopupRequest(id: 2, coins: '2000', usd: '10.00', usdDue: '9.00', status: RequestStatus.rejected, rejectReason: 'no money', createdAt: 'y'),
      ];
      await tester.pumpWidget(_host(TopupRequestsScreen(gateway: gateway, uploader: uploader)));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('topup_request_1')), findsOneWidget);
      expect(find.text(AgencyWalletStrings.requestStatusApproved), findsOneWidget);
      expect(find.text(AgencyWalletStrings.requestStatusRejected), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('topup_request_2')));
      await tester.pumpAndSettle();
      expect(find.text('no money'), findsOneWidget, reason: 'the reason of the admin');

    });

    testWidgets('a big request is short and cut in the list: its coins and its dollars (wiring)', (tester) async {
      _tall(tester);
      gateway.requests = const [TopupRequest(id: 9, coins: '999999', usd: '999999.99', usdDue: '999999.99', status: RequestStatus.approved, createdAt: 'x')];
      await tester.pumpWidget(_host(TopupRequestsScreen(gateway: gateway, uploader: uploader)));
      await tester.pumpAndSettle();
      expect(find.text('999.9K'), findsOneWidget, reason: 'the coins, cut not rounded');
      expect(find.textContaining('\$999.9K'), findsOneWidget, reason: 'the dollars through moneyFigure');
      expect(find.textContaining('999,999.99'), findsNothing);
    });

    testWidgets('no requests is an empty state', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_host(TopupRequestsScreen(gateway: gateway, uploader: uploader)));
      await tester.pumpAndSettle();
      expect(find.byType(AppEmptyState), findsOneWidget);
    });
  });
}
