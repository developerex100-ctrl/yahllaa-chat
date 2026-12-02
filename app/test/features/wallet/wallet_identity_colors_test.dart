import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';

import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show logRow, myStore;

/// The wallet draws its colours from the panel's roles, in every identity the panel's six colours can make and in both looks. An amount
/// is a text, so it takes the roles made for text (`success_ink`, `danger_ink`), not the fills (`success`, `danger`): the two are the same
/// colour only where the fill already reads on the card, which is not the case for the green in the light look nor for the red in the dark one.
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  Color? inkOf(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style?.color;

  for (final id in walletIdentities) {
    for (final dark in [false, true]) {
      final look = '$id ${dark ? 'dark' : 'light'}';

      testWidgets('$look: the coin record paints a credit and a debit with the success and danger text roles', (tester) async {
        installIdentity(id);
        answers['GET /coins-log?page=1'] = pagedEnvelope([logRow(2, amount: -40, title: 'Rose'), logRow(1, amount: 250)]);
        await pumpWalk(tester, const CoinsLogScreen(), dark: dark, ratio: 1);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(inkOf(tester, '+250'), AppRole.successText);
        expect(inkOf(tester, '-40'), AppRole.dangerText);
      });

      testWidgets('$look: the wallet screen header is the panel bar and its title the on-bar ink', (tester) async {
        installIdentity(id);
        answers['GET /my-store'] = myStore();
        await pumpWalk(tester, const CoinsScreen(), dark: dark, ratio: 1);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, AppRole.bar);
        expect(inkOf(tester, 'Wallet'), AppRole.onBar);
      });
    }
  }
}
