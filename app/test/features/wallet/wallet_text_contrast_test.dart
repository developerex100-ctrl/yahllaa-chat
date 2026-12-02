import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';

import 'wallet_text_audit.dart';
import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show logRow, myStore;

/// Every text the wallet draws reads at 4.5:1 or more on what is painted behind it, and every icon at 3:1, in every identity (the defaults,
/// a red, a cream yellow) and in both looks. The contrast is read from the pixels of the screen, not from a role: the green of a credit and
/// the red of a debit are the panel's fills (`success`, `danger`), and a fill is not a text colour; the roles made for text are `success_ink`
/// and `danger_ink`, and only a measurement tells the two apart on the card the amount sits on (3.1:1 for the green in the light look, 3.7:1
/// for the red in the dark one, on the red identity).
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  /// The picture of the frame at one pixel per logical pixel (a reading does not need more), then every text under [within].
  Future<List<TextReading>> readFrame(WidgetTester tester, {Finder? within}) async => readTexts(tester, await capture(tester), within: within);

  void expectReadable(List<TextReading> texts, List<String> seen) {
    expect(texts.map((t) => t.text), containsAll(seen), reason: 'the reading found the texts it is about');
    final weak = texts.where((t) => !t.readable).toList();
    expect(weak, isEmpty, reason: 'texts under $readableRatio:1, icons under $iconRatio:1:\n${weak.join('\n')}');
  }

  for (final id in walletIdentities) {
    for (final dark in [false, true]) {
      final look = '$id ${dark ? 'dark' : 'light'}';

      testWidgets('$look: the wallet screen reads', (tester) async {
        installIdentity(id);
        answers['GET /my-store'] = myStore();
        await pumpWalk(tester, const CoinsScreen(), dark: dark, ratio: 1);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expectReadable(await readFrame(tester), ['Wallet', 'My Coins', 'Record', 'Recharge', AppNum.full(1500)]);
      });

      testWidgets('$look: the coin record reads, the credit and the debit too', (tester) async {
        installIdentity(id);
        answers['GET /coins-log?page=1'] = pagedEnvelope([logRow(2, amount: -40, title: 'Rose'), logRow(1, amount: 250)]);
        await pumpWalk(tester, const CoinsLogScreen(), dark: dark, ratio: 1);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expectReadable(await readFrame(tester), ['Coins record', 'Rose', '+250', '-40']);
      });

      testWidgets('$look: the spend dialog reads, with enough coins', (tester) async {
        installIdentity(id);
        await pumpWalk(tester, const Scaffold(), dark: dark, ratio: 1);
        await openSpendDialog(tester);
        expect(tester.takeException(), isNull);
        expectReadable(await readFrame(tester, within: find.byType(Dialog)), ['Send gift', 'Rose', 'Price', 'Your balance', 'Balance after purchase', 'Cancel', 'Confirm']);
      });

      testWidgets('$look: the spend dialog reads, when the coins do not cover it', (tester) async {
        installIdentity(id);
        await pumpWalk(tester, const Scaffold(), dark: dark, ratio: 1);
        await openSpendDialog(tester, price: 2000, shortfall: true);
        expect(tester.takeException(), isNull);
        expectReadable(await readFrame(tester, within: find.byType(Dialog)), ['Not enough coins', 'You need 500 more coins', 'Recharge']);
      });
    }
  }
}
