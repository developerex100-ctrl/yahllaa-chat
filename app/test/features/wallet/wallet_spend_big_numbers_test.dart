import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/spend_price/price_parse.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/balance/balance_store.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_api.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_cubit.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_models.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_panel.dart';
import 'package:general/src/features/wallet/spend/spend_confirm_dialog.dart';
import 'package:general/src/features/wallet/spend/spend_guard.dart';
import 'package:general/src/features/wallet/spend/wallet_spend_places.dart';
import 'package:general/src/features/wallet/wallet_balance.dart';

/// 100 billion coins through every wallet reader that takes a figure from the server or from another feature: the spend quote, the spend
/// places, the balance place, the diamonds endpoints and the dialogs that print them. The figure arrives as an int, a decimal text
/// ("100000000000.00") or E-notation ("1.0E+11"), and is drawn whole with its separators, never shortened to "100B".
const _hundredBillion = '100,000,000,000';

class _Dio extends Fake implements DioFactory {
  _Dio({this.getBody, this.postBody, this.postStatus = 200});

  final Object? getBody;
  final Object? postBody;
  final int postStatus;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final isGet = invocation.memberName == #get;
    return Future<Response<dynamic>>.value(Response<dynamic>(
      requestOptions: RequestOptions(path: ''),
      data: isGet ? getBody : postBody,
      statusCode: isGet ? 200 : postStatus,
    ));
  }
}

class _Api implements UserDiamondApi {
  _Api(this.balance);

  final int balance;

  @override
  Future<UserDiamondSummary> summary() async => UserDiamondSummary(balance: balance, rate: 1);

  @override
  Future<({List<UserDiamondLine> lines, bool hasMore})> log(int page) async => (lines: <UserDiamondLine>[], hasMore: false);

  @override
  Future<UserDiamondConversion> convert({required int amount, required int expectedCoins, required String key}) =>
      throw UnimplementedError();
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_wallet_bignum_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    registerSpendPlaces();
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() => SpendGuard.quoteLoader = ({String? priceConfigKey}) async => const SpendQuote());

  Widget app(Widget home) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: home),
      );

  /// A screen whose button asks [place] with [args] (plus its own context) and keeps the answer.
  Widget asker(String place, Map<String, Object?> args) => Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Places.call(place, {...args, 'context': context}),
            child: const Text('ask'),
          ),
        ),
      );

  String textOf(WidgetTester tester, Key key) =>
      (tester.widget<Text>(find.descendant(of: find.byKey(key), matching: find.byType(Text)))).data!;

  group('the spend quote', () {
    test('reads a big balance and price in any shape', () {
      final q = SpendGuard.quoteOf({'user_coins': '100000000000.00', 'family_price': '1.0E+11'}, 'family_price');
      expect(q.balance, 100000000000);
      expect(q.price, 100000000000);
      expect(SpendGuard.quoteOf({'user_coins': 9000000000000000.0}, null).balance, 9000000000000000);
      expect(SpendGuard.quoteOf({'user_coins': '8999999999999999'}, null).balance, 8999999999999999);
      expect(SpendGuard.quoteOf('nothing', null).balance, isNull);
    });

    test('parsePrice keeps every unit and still rounds a fraction up', () {
      expect(parsePrice('100000000000.00'), 100000000000);
      expect(parsePrice('1.0E+11'), 100000000000);
      expect(parsePrice('9000000000000000'), 9000000000000000);
      expect(parsePrice('9007199254740993'), 9007199254740993, reason: '2^53 + 1 is not a double');
      expect(parsePrice('99.5'), 100);
      expect(parsePrice(12.2), 13);
      expect(parsePrice('-0.5'), isNull);
      expect(parsePrice('1,000,000,000,000'), 1000000000000);
    });
  });

  group('the spend places', () {
    testWidgets('confirm: a price sent as decimal text is drawn whole, with what is left', (tester) async {
      SpendGuard.quoteLoader = ({String? priceConfigKey}) async => const SpendQuote(balance: 300000000000);
      await tester.pumpWidget(app(asker(spendConfirmPlace, {'price': '100000000000.00'})));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();

      expect(textOf(tester, SpendConfirmDialog.priceKey), _hundredBillion);
      expect(textOf(tester, SpendConfirmDialog.balanceKey), '300,000,000,000');
      expect(textOf(tester, SpendConfirmDialog.afterKey), '200,000,000,000');
    });

    testWidgets('confirm: the fallback price in E-notation is the price when the server has none', (tester) async {
      SpendGuard.quoteLoader = ({String? priceConfigKey}) async => const SpendQuote(balance: 300000000000);
      await tester.pumpWidget(app(asker(spendConfirmPlace, {'priceConfigKey': 'family_price', 'fallbackPrice': '1.0E+11'})));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();

      expect(textOf(tester, SpendConfirmDialog.priceKey), _hundredBillion);
    });

    testWidgets('shortfall: a price and a balance sent as text give the exact missing amount', (tester) async {
      await tester.pumpWidget(app(asker(spendShortfallPlace, {'price': '100000000000.00', 'balance': '1.0E+9'})));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();

      expect(textOf(tester, SpendConfirmDialog.priceKey), _hundredBillion);
      expect(textOf(tester, SpendConfirmDialog.balanceKey), '1,000,000,000');
      expect(textOf(tester, SpendConfirmDialog.shortfallKey), 'You need 99,000,000,000 more coins');
    });

    testWidgets('failure: the confirmed price as decimal text is compared with the live balance', (tester) async {
      SpendGuard.quoteLoader = ({String? priceConfigKey}) async => const SpendQuote(balance: 1000000000);
      await tester.pumpWidget(app(asker(spendFailurePlace, {'price': '100000000000.00', 'message': 'refused'})));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();

      expect(textOf(tester, SpendConfirmDialog.shortfallKey), 'You need 99,000,000,000 more coins');
    });

    test('quote: a big balance and price come back whole', () async {
      SpendGuard.quoteLoader = ({String? priceConfigKey}) async => const SpendQuote(balance: 9000000000000000, price: 100000000000);

      final answer = await Places.call(spendQuotePlace, {'priceConfigKey': 'family_price'});

      expect(answer, {'balance': 9000000000000000, 'price': 100000000000});
    });
  });

  group('the balance place', () {
    test('adjust takes the deltas as text or E-notation without losing a unit', () async {
      // the first reading answers, every later one (adjustLocally asks for the real figure) waits: the local figure stays
      var reads = 0;
      final store = BalanceStore(fetch: () => ++reads == 1 ? Future.value(const BalanceReading()) : Completer<BalanceReading>().future);
      await store.refresh();
      final view = WalletBalanceView(() => store, () {});

      await view.call({'op': 'adjust', 'coins': '100000000000.00', 'diamonds': '1.0E+11'});

      expect(store.snapshot.value.coins, 100000000000);
      expect(store.snapshot.value.diamonds, 100000000000);

      await view.call({'op': 'adjust', 'coins': 8000000000000000, 'diamonds': 0});
      expect(store.snapshot.value.coins, 8000100000000000, reason: '1e11 + 8e15');
    });
  });

  group('the diamonds endpoints', () {
    test('the ledger page count may come as text or E-notation', () async {
      Future<bool> hasMore(Object? lastPage) async {
        final api = UserDiamondApi(_Dio(getBody: {
          'data': [],
          'paginates': {
            'meta': {'last_page': lastPage}
          }
        }));
        return (await api.log(2)).hasMore;
      }

      expect(await hasMore('3'), isTrue);
      expect(await hasMore('3.0'), isTrue, reason: 'a page count sent as "3.0" is 3, not unknown');
      expect(await hasMore('2'), isFalse);
      expect(await hasMore('1.0E+1'), isTrue);
    });

    test('a moved price answers its new rate whatever shape it is in', () async {
      for (final rate in <Object>['20', '20.0', 20, '2.0E+1']) {
        final api = UserDiamondApi(_Dio(postStatus: 409, postBody: {
          'message': 'moved',
          'data': {'diamonds_per_coin': rate}
        }));
        try {
          await api.convert(amount: 100, expectedCoins: 10, key: 'k');
          fail('a refused conversion must throw');
        } on UserDiamondRefusal catch (e) {
          expect(e.priceChanged, isTrue);
          expect(e.newRate, 20, reason: '$rate');
        }
      }
    });
  });

  group('the diamonds tab', () {
    Widget host(UserDiamondCubit cubit) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(home: Scaffold(body: UserDiamondPanel(cubit: cubit))),
        );

    testWidgets('100 billion diamonds: the balance shortens, the preview of what they buy is written whole', (tester) async {
      final cubit = UserDiamondCubit(_Api(100000000000), newKey: () => 'k');
      await tester.pumpWidget(host(cubit));
      await tester.pumpAndSettle();
      expect(find.text('100B'), findsOneWidget, reason: 'the balance shortens (a balance is a big figure)');

      await tester.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '100000000000');
      await tester.pump();
      final preview = tester
          .widgetList<Text>(find.descendant(of: find.byKey(UserDiamondPanel.previewKey), matching: find.byType(Text)))
          .map((w) => w.data)
          .whereType<String>()
          .last;
      expect(preview, _hundredBillion);
    });
  });
}
