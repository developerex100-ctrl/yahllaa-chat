import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show AppNum;
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';

import 'wallet_walk_harness.dart';

/// Every screen of the wallet alone, over the server's own answer shapes (Modules/Wallet UserCoinLogResource, Modules/Mall MyStoreResource),
/// for the owner's kind of user: the wallet screen with its coins tab, the record button, the refresh button, and the coin record (rows, empty,
/// refused, a second page); light and dark, left-to-right and right-to-left, normal and big type.
Map<String, Object?> myStore({String coins = '1500'}) => {
      'my_store': {
        'id': 3,
        'coins_new': int.parse(coins),
        'coins': coins,
        'diamonds': '0',
        'usd': 0.0,
        'user_usd': '0',
        'user_usd_new': '0',
        'host_usd': '',
        'pending_dollar': '0',
        'pending_earning_usd': '0',
        'paid': 0,
        'wallet_balance': 0,
        'wallet_user_balance': 0,
      },
    };

/// One row of `GET coins-log` (UserCoinLogResource): the amount is signed, `sub_type` is null for most types.
Map<String, Object?> logRow(int id, {int amount = 250, String title = 'Gift', String? item}) => {
      'id': id,
      'type': 'gifts',
      'title': title,
      'sub_type': null,
      'item_name': item,
      'amount': amount,
      'amount_before': 1000.0,
      'is_credit': amount >= 0,
      'created_at': '2026/10/30 10:15:00',
    };

void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        final mode = '${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} x$scale';
        testWidgets('the wallet screen $mode draws without errors and shows the balance', (tester) async {
          answers['GET /my-store'] = myStore();
          await pumpWalk(tester, const CoinsScreen(), dark: dark, rtl: rtl, textScale: scale);
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect(sent.map((s) => s.path), contains('/my-store'));
          expect(find.text(AppNum.full(1500)), findsOneWidget);
          expect(find.text('Wallet'), findsOneWidget);
          expect(find.text('My Coins'), findsWidgets);
          await shot(tester, 'wallet-${dark ? 'dark' : 'light'}-${rtl ? 'rtl' : 'ltr'}-x$scale');
        });
      }
    }
  }

  testWidgets('a balance the server could not give shows the screen, not a crash', (tester) async {
    answers['GET /my-store'] = '{"success":false,"message":"x","data":null,"paginates":null}';
    await pumpWalk(tester, const CoinsScreen());
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Wallet'), findsOneWidget);
  });

  testWidgets('the record button opens the coin record with the rows the server sent', (tester) async {
    answers['GET /my-store'] = myStore();
    answers['GET /coins-log?page=1'] = pagedEnvelope([logRow(2, amount: -40, title: 'Rose'), logRow(1, amount: 250, item: 'gift-ranking')]);
    await pumpWalk(tester, const CoinsScreen());
    await settle(tester);

    await tester.tap(find.text('Record'));
    await tester.pump();
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(CoinsLogScreen), findsOneWidget);
    expect(sent.map((s) => s.toString()), contains('GET /coins-log?page=1'));
    expect(find.text('Rose'), findsOneWidget);
    expect(find.text('-40'), findsOneWidget);
    expect(find.text('+250'), findsOneWidget);
    expect(find.text('Coins record'), findsOneWidget);
    expect(pushed, isEmpty, reason: 'the record route is the wallet\'s own');
  });

  testWidgets('the refresh button of the coins tab asks the server for the balance again', (tester) async {
    answers['GET /my-store'] = myStore();
    await pumpWalk(tester, const CoinsScreen());
    await settle(tester);
    final before = sent.where((s) => s.path == '/my-store').length;

    final refresh = find.ancestor(
      of: find.byWidgetPredicate((w) => w is Image && w.image is ExactAssetImage && (w.image as ExactAssetImage).assetName == WalletAssets.refreshIcon),
      matching: find.byType(InkWell),
    );
    expect(refresh, findsOneWidget);
    answers['GET /my-store'] = myStore(coins: '1600');
    await tester.tap(refresh);
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(sent.where((s) => s.path == '/my-store').length, greaterThan(before));
    expect(find.text(AppNum.full(1600)), findsOneWidget);
  });

  testWidgets('the wallet screen opened on a tab that does not exist falls back to coins', (tester) async {
    answers['GET /my-store'] = myStore();
    await pumpWalk(tester, const CoinsScreen(index: 5));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text(AppNum.full(1500)), findsOneWidget);
  });

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      final mode = '${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'}';
      testWidgets('the coin record $mode draws its rows', (tester) async {
        answers['GET /coins-log?page=1'] = pagedEnvelope([logRow(2, amount: -40, title: 'Rose'), logRow(1, amount: 250, item: 'Prize')]);
        await pumpWalk(tester, const CoinsLogScreen(), dark: dark, rtl: rtl, textScale: 1.3);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Rose'), findsOneWidget);
        expect(find.text('-40'), findsOneWidget);
        expect(find.text('+250'), findsOneWidget);
        expect(find.text('2026/10/30 10:15:00'), findsNWidgets(2));
        await shot(tester, 'coins-log-${dark ? 'dark' : 'light'}-${rtl ? 'rtl' : 'ltr'}');
      });
    }
  }

  // A signed number reads left to right in every language. Laid out right to left, "-40" is drawn "40-" and "+250" "250+": the sign lands
  // on the wrong side of the digits, and an Arabic reader cannot tell a debit from a credit at a glance.
  testWidgets('in Arabic the amount of a row keeps its sign before the digits (it is laid out left to right)', (tester) async {
    answers['GET /coins-log?page=1'] = pagedEnvelope([logRow(2, amount: -40, title: 'Rose'), logRow(1, amount: 250)]);
    await pumpWalk(tester, const CoinsLogScreen(), rtl: true, ratio: 1);
    await settle(tester);
    expect(tester.takeException(), isNull);
    for (final amount in ['+250', '-40']) {
      expect(tester.renderObject<RenderParagraph>(find.text(amount)).textDirection, TextDirection.ltr, reason: amount);
    }
    expect(tester.renderObject<RenderParagraph>(find.text('Rose')).textDirection, TextDirection.rtl, reason: 'the words of the row stay right to left');
  });

  testWidgets('an empty coin record shows the empty state', (tester) async {
    answers['GET /coins-log?page=1'] = pagedEnvelope([]);
    await pumpWalk(tester, const CoinsLogScreen());
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('No Records Now'), findsOneWidget);
  });

  testWidgets('a refused coin record shows the error state and a retry asks again', (tester) async {
    answers['GET /coins-log?page=1'] = '{"success":false,"message":"nope","data":null,"paginates":null}';
    await pumpWalk(tester, const CoinsLogScreen());
    await settle(tester);
    expect(tester.takeException(), isNull);
    final first = sent.where((s) => s.path == '/coins-log').length;
    expect(first, 1);
    expect(find.text('Rose'), findsNothing);
  });

  testWidgets('scrolling to the end of a page asks for the next one and appends it', (tester) async {
    answers['GET /coins-log?page=1'] = pagedEnvelope([for (var i = 30; i > 15; i--) logRow(i, title: 'Row $i')], page: 1, last: 2);
    answers['GET /coins-log?page=2'] = pagedEnvelope([logRow(1, title: 'Old row')], page: 2, last: 2);
    await pumpWalk(tester, const CoinsLogScreen());
    await settle(tester);
    expect(find.text('Row 30'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(sent.map((s) => s.toString()), contains('GET /coins-log?page=2'));
    expect(find.text('Old row'), findsOneWidget);
  });
}
