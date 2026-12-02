import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/presentation/coin_icon.dart';
import 'package:general/src/features/wallet/spend/spend_confirm_dialog.dart';
import 'package:general/src/features/wallet/spend/spend_guard.dart';
import 'package:general/src/features/wallet/wallet_strings.dart';

import 'wallet_text_audit.dart';
import 'wallet_walk_harness.dart';

/// Every number the spend dialog shows has its unit beside it: the coin picture and the word the wallet names the currency by. The word is
/// a plural of the translation (`Coin unit.zero|one|two|few|many|other`), so the language's own rules pick the form; the caller sends no
/// unit; the title is the caller's to give or the wallet's. The words are the server's own files: WALLET_I18N_ROOT is a checkout of it.
void main() {
  final root = Platform.environment['WALLET_I18N_ROOT'];

  setUpAll(() async {
    await loadWalkFonts();
    if (root == null || root.isEmpty) throw StateError('these tests read the server\'s texts: set WALLET_I18N_ROOT to a checkout of it');
    Map<String, dynamic> read(String path) => jsonDecode(File('$root/$path').readAsStringSync()) as Map<String, dynamic>;
    walkArabic = {...read('database/i18n/app/ar.json'), ...read('Modules/Wallet/Resources/i18n/app/ar.json')};
    walkEnglish = read('Modules/Wallet/Resources/i18n/app/en.json');
  });
  setUp(walkSetUp);
  tearDown(walkTearDown);

  Finder inRow(Key key) => find.ancestor(of: find.byKey(key), matching: find.byType(Row)).first;

  /// The unit beside the amount of a row: the last text of the row.
  String? unitOf(WidgetTester tester, Key key) {
    final texts = find.descendant(of: inRow(key), matching: find.byType(Text));
    if (texts.evaluate().length < 3) return null;
    return tester.widget<Text>(texts.last).data;
  }

  Finder coinIn(Key key) => find.descendant(of: inRow(key), matching: find.byType(CoinIcon));

  /// The dialog as a feature asks for it: a price of 1 and the live balance [balance].
  Future<void> open(WidgetTester tester, {required int balance, int price = 1, bool dark = false, bool rtl = false}) async {
    await pumpWalk(tester, const Scaffold(), dark: dark, rtl: rtl, ratio: 1);
    await openSpendDialog(tester, price: price, balance: balance);
  }

  group('the form follows the language\'s plural rules', () {
    // the owner's word for the coin is «كوينز»: one form for every count (the plural keys stay, the language's rules still pick one)
    const arabic = {
      0: 'كوينز',
      1: 'كوينز',
      2: 'كوينز',
      3: 'كوينز',
      10: 'كوينز',
      11: 'كوينز',
      99: 'كوينز',
      100: 'كوينز',
      1000000: 'كوينز',
    };
    arabic.forEach((n, word) {
      testWidgets('Arabic $n: $word', (tester) async {
        await open(tester, balance: n, rtl: true);
        expect(unitOf(tester, SpendConfirmDialog.balanceKey), word);
      });
    });

    const english = {0: 'coins', 1: 'coin', 2: 'coins', 1000000: 'coins'};
    english.forEach((n, word) {
      testWidgets('English $n: $word', (tester) async {
        await open(tester, balance: n);
        expect(unitOf(tester, SpendConfirmDialog.balanceKey), word);
      });
    });

    testWidgets('the price and the balance after take their own number\'s form', (tester) async {
      await open(tester, balance: 4, price: 2, rtl: true);
      expect(unitOf(tester, SpendConfirmDialog.priceKey), 'كوينز');
      expect(unitOf(tester, SpendConfirmDialog.balanceKey), 'كوينز');
      expect(unitOf(tester, SpendConfirmDialog.afterKey), 'كوينز');
    });
  });

  for (final rtl in [false, true]) {
    for (final dark in [false, true]) {
      final look = '${rtl ? 'ar' : 'en'} ${dark ? 'dark' : 'light'}';

      testWidgets('$look: the coin picture and the unit show on every amount, readable', (tester) async {
        await open(tester, balance: 1500, price: 250, dark: dark, rtl: rtl);

        for (final key in [SpendConfirmDialog.priceKey, SpendConfirmDialog.balanceKey, SpendConfirmDialog.afterKey]) {
          expect(coinIn(key), findsOneWidget, reason: '$look: $key has no coin picture');
          expect(unitOf(tester, key), isNotNull, reason: '$look: $key has no unit');
          expect(unitOf(tester, key), isNot(contains('Coin unit')), reason: 'the unit is the translated word, not its key');
        }
        final readings = await readTexts(tester, await capture(tester), within: find.byType(Dialog));
        final units = readings.where((r) => r.text == (rtl ? 'كوينز' : 'coins')).toList();
        expect(units.length, 3, reason: '$look: the unit is painted three times');
        expect(units.where((r) => !r.readable), isEmpty, reason: '$look: a unit the eye cannot read:\n${units.join('\n')}');
      });
    }
  }

  testWidgets('a server whose bundle has no plural keys shows the plain word, never the key', (tester) async {
    final english = walkEnglish;
    walkEnglish = <String, dynamic>{};
    addTearDown(() => walkEnglish = english);
    await open(tester, balance: 5);

    expect(unitOf(tester, SpendConfirmDialog.balanceKey), 'Coins');
  });

  testWidgets('a free item shows no unit on its price (nothing is spent), the balance still does', (tester) async {
    await pumpWalk(tester, const Scaffold(), ratio: 1);
    await openSpendDialog(tester, price: 0, balance: 1500);

    expect(unitOf(tester, SpendConfirmDialog.priceKey), isNull);
    expect(unitOf(tester, SpendConfirmDialog.balanceKey), 'coins');
  });

  testWidgets('the shortfall dialog has the picture and the unit on the price and on the balance', (tester) async {
    await pumpWalk(tester, const Scaffold(), ratio: 1);
    await openSpendDialog(tester, price: 2500, balance: 100, shortfall: true);

    expect(unitOf(tester, SpendConfirmDialog.priceKey), 'coins');
    expect(unitOf(tester, SpendConfirmDialog.balanceKey), 'coins');
    expect(coinIn(SpendConfirmDialog.priceKey), findsOneWidget);
  });

  testWidgets('the title the caller gives is the dialog title', (tester) async {
    await pumpWalk(tester, const Scaffold(), ratio: 1);
    await openSpendDialog(tester, title: 'Confirm purchase');

    expect(find.text('Confirm purchase'), findsOneWidget);
  });

  testWidgets('a caller that gives no title gets the wallet\'s own, and the unit is still there', (tester) async {
    await pumpWalk(tester, const Scaffold(), ratio: 1);
    SpendGuard.quoteLoader = ({String? priceConfigKey}) async => const SpendQuote(balance: 900);
    SpendGuard.confirm(tester.element(find.byType(Scaffold).first), price: 300);
    await settle(tester);

    expect(find.text(WalletStrings.spendConfirmTitle), findsOneWidget);
    expect(unitOf(tester, SpendConfirmDialog.priceKey), 'coins');
  });
}
