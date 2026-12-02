import 'package:general/src/features/wallet/wallet_routes.dart';
import 'package:general/src/features/wallet/wallet_strings.dart';
import 'dart:io';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/spend/spend_confirm_dialog.dart';
import 'package:general/src/components/spend_price/price_parse.dart';
import 'package:general/src/features/wallet/spend/spend_guard.dart';

/// THE GATE IN FRONT OF EVERY COIN SPEND (#108).
///
/// The owner created a family and was told "Insufficient balance" without ever
/// being shown what it cost. Every spend now goes through SpendGuard: price,
/// live balance and what is left, then Confirm - or, when the balance falls
/// short, the missing amount and Recharge, with no request sent at all.
void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_spend_dialog_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() => SpendGuard.quoteLoader = _unreachable);

  Widget app(Widget home) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: home,
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => Scaffold(body: Text('route:${settings.name}')),
          ),
        ),
      );

  String textOf(WidgetTester tester, Key key) =>
      (tester.widget<Text>(find.descendant(
        of: find.byKey(key),
        matching: find.byType(Text),
      ))).data!;

  /// AnimatedDialog wraps its confirm button in an InkWell with an
  /// onDoubleTap, so a single tap only resolves after the double-tap window -
  /// a timer, which pumpAndSettle alone does not wait for.
  Future<void> tapConfirmSlot(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  /// A screen whose button runs the real SpendGuard flow and counts how many
  /// times the purchase request would have gone out.
  Widget purchaseScreen({
    int? price,
    String? priceConfigKey,
    required void Function(int? confirmedPrice) callApi,
  }) =>
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final approval = await SpendGuard.confirm(
                context,
                title: 'Create family',
                price: price,
                priceConfigKey: priceConfigKey,
              );
              if (approval != null) callApi(approval.price);
            },
            child: const Text('buy'),
          ),
        ),
      );

  testWidgets('sufficient balance: price, balance and what is left; Confirm '
      'sends the request once', (tester) async {
    SpendGuard.quoteLoader =
        ({String? priceConfigKey}) async => const SpendQuote(balance: 1500);
    var calls = 0;
    await tester.pumpWidget(app(purchaseScreen(price: 300, callApi: (_) => calls++)));

    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();

    expect(textOf(tester, SpendConfirmDialog.priceKey), '300');
    expect(textOf(tester, SpendConfirmDialog.balanceKey), '1,500');
    expect(textOf(tester, SpendConfirmDialog.afterKey), '1,200');
    expect(find.byKey(SpendConfirmDialog.shortfallKey), findsNothing);
    expect(find.text(WalletStrings.recharge), findsNothing);

    await tapConfirmSlot(tester, StringManager.confirm);

    expect(calls, 1);
    expect(find.byType(SpendConfirmDialog), findsNothing);
  });

  testWidgets('insufficient balance: the missing amount and Recharge, no '
      'Confirm, and the request is never sent', (tester) async {
    SpendGuard.quoteLoader =
        ({String? priceConfigKey}) async => const SpendQuote(balance: 100);
    var calls = 0;
    await tester.pumpWidget(app(purchaseScreen(price: 2500, callApi: (_) => calls++)));

    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();

    expect(textOf(tester, SpendConfirmDialog.priceKey), '2,500');
    expect(textOf(tester, SpendConfirmDialog.balanceKey), '100');
    expect(find.byKey(SpendConfirmDialog.shortfallKey), findsOneWidget);
    expect(find.byKey(SpendConfirmDialog.afterKey), findsNothing);
    expect(find.text(StringManager.confirm), findsNothing);

    await tapConfirmSlot(tester, WalletStrings.recharge);

    expect(calls, 0);
    expect(find.byType(SpendConfirmDialog), findsNothing);
    expect(find.text('route:${WalletRoutes.coinsPage}'), findsOneWidget);
  });

  testWidgets('the shortfall is price minus balance', (tester) async {
    await tester.pumpWidget(app(Scaffold(
      body: SpendConfirmDialog(
        title: 't',
        price: 2500,
        loadQuote: () async => const SpendQuote(balance: 100),
        onRecharge: (_) {},
      ),
    )));
    await tester.pumpAndSettle();

    // The key is the English template; without a loaded locale tr() returns
    // it with the named argument substituted.
    expect(textOf(tester, SpendConfirmDialog.shortfallKey),
        'You need 2,400 more coins');
  });

  testWidgets('Cancel closes the dialog and the request is never sent',
      (tester) async {
    SpendGuard.quoteLoader =
        ({String? priceConfigKey}) async => const SpendQuote(balance: 9000);
    var calls = 0;
    await tester.pumpWidget(app(purchaseScreen(price: 300, callApi: (_) => calls++)));

    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(StringManager.cancel));
    await tester.pumpAndSettle();

    expect(calls, 0);
    expect(find.byType(SpendConfirmDialog), findsNothing);
  });

  testWidgets('Confirm does nothing while the live balance is still loading',
      (tester) async {
    var calls = 0;
    SpendGuard.quoteLoader = ({String? priceConfigKey}) =>
        Future.delayed(const Duration(seconds: 5), () => const SpendQuote(balance: 1000));
    await tester.pumpWidget(app(purchaseScreen(price: 300, callApi: (_) => calls++)));

    await tester.tap(find.text('buy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    await tester.tap(find.text(StringManager.confirm));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));

    expect(calls, 0);
    expect(find.byType(SpendConfirmDialog), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('a server-priced item reads its price from the config row it is '
      'charged from', (tester) async {
    String? askedKey;
    int? confirmedPrice;
    SpendGuard.quoteLoader = ({String? priceConfigKey}) async {
      askedKey = priceConfigKey;
      return const SpendQuote(balance: 800, price: 500);
    };
    await tester.pumpWidget(app(purchaseScreen(
        priceConfigKey: 'family_price',
        callApi: (p) => confirmedPrice = p)));

    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();

    expect(askedKey, 'family_price');
    expect(textOf(tester, SpendConfirmDialog.priceKey), '500');
    expect(textOf(tester, SpendConfirmDialog.afterKey), '300');

    // The price the user saw is the one a refusal is later judged against.
    await tapConfirmSlot(tester, StringManager.confirm);
    expect(confirmedPrice, 500);
  });

  testWidgets('an unknown price is never shown as free: the server decides and '
      'Confirm stays available', (tester) async {
    SpendGuard.quoteLoader =
        ({String? priceConfigKey}) async => const SpendQuote(balance: 800);
    var calls = 0;
    await tester.pumpWidget(app(purchaseScreen(callApi: (_) => calls++)));

    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();

    expect(textOf(tester, SpendConfirmDialog.priceKey), '—');
    expect(find.byKey(SpendConfirmDialog.unknownPriceKey), findsOneWidget);
    await tapConfirmSlot(tester, StringManager.confirm);
    expect(calls, 1);
  });

  testWidgets('a genuine zero price reads "Free", not "—"', (tester) async {
    await tester.pumpWidget(app(Scaffold(
      body: SpendConfirmDialog(
        title: 't',
        price: 0,
        loadQuote: () async => const SpendQuote(balance: 40),
        onRecharge: (_) {},
      ),
    )));
    await tester.pumpAndSettle();

    expect(textOf(tester, SpendConfirmDialog.priceKey), WalletStrings.free);
    expect(textOf(tester, SpendConfirmDialog.afterKey), '40');
  });

  group('a refused spend (the balance moved between confirm and charge)', () {
    Widget failingScreen({required int? price}) => Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => SpendGuard.reportFailure(
                context: context,
                price: price,
                message: 'Insufficient balance, please go to recharge!',
              ),
              child: const Text('fail'),
            ),
          ),
        );

    testWidgets('balance now below the price: the same shortfall dialog',
        (tester) async {
      SpendGuard.quoteLoader =
          ({String? priceConfigKey}) async => const SpendQuote(balance: 50);
      await tester.pumpWidget(app(failingScreen(price: 300)));

      await tester.tap(find.text('fail'));
      await tester.pumpAndSettle();

      expect(find.byType(SpendConfirmDialog), findsOneWidget);
      expect(textOf(tester, SpendConfirmDialog.shortfallKey),
          'You need 250 more coins');
      expect(find.text(WalletStrings.recharge), findsOneWidget);
    });

    testWidgets('balance still covers the price: the server message, no '
        'shortfall dialog', (tester) async {
      SpendGuard.quoteLoader =
          ({String? priceConfigKey}) async => const SpendQuote(balance: 5000);
      await tester.pumpWidget(app(failingScreen(price: 300)));

      await tester.tap(find.text('fail'));
      await tester.pumpAndSettle();

      expect(find.byType(SpendConfirmDialog), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });
  });

  test('prices are parsed, never guessed', () {
    expect(parsePrice(250), 250);
    expect(parsePrice('1,000'), 1000);
    expect(parsePrice('99.5'), 100);
    expect(parsePrice(''), isNull);
    expect(parsePrice('0'), 0);
    expect(parsePrice(-5), isNull);
    expect(parsePrice(null), isNull);
    expect(parsePrice('free'), isNull);
  });
}

Future<SpendQuote> _unreachable({String? priceConfigKey}) =>
    throw StateError('quoteLoader not stubbed');
