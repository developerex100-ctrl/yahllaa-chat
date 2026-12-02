import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';

import '../../core/ui/identity_roles.dart';
import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show logRow;

/// The ring that turns while the coin record is pulled down is a stroke on the page, and a stroke is a mark that has to show: 3:1 on the page
/// (WCAG 1.4.11) in the eight identities of `test/core/ui/fixtures/identities.json` and both looks. The brand colour itself is 1.06:1 to 1.38:1
/// on a light page in the four pale identities (a white, two yellows, a pastel); the panel's `primary_edge` role is the brand colour where it
/// shows and the deeper tone of it where it does not. So the wallet reads that role and never `ColorManager.primary`.
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  for (final identity in loadIdentities().entries) {
    for (final dark in [false, true]) {
      testWidgets('${identity.key} ${dark ? 'dark' : 'light'}: the pull-to-refresh ring shows on the page', (tester) async {
        answers['GET /coins-log?page=1'] = pagedEnvelope([logRow(1, amount: 250)]);
        PanelColors.install({'light': identity.value['light'], 'dark': identity.value['dark']});
        await pumpWalk(tester, const CoinsLogScreen(), dark: dark, ratio: 1);
        await settle(tester);
        expect(tester.takeException(), isNull);

        final indicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
        final page = ColorManager.role.background;
        final ratio = ColorManager.contrastRatio(indicator.color!, page);
        expect(ratio, greaterThanOrEqualTo(3), reason: 'ring ${indicator.color} on page $page is $ratio:1');
        expect(indicator.color, AppRole.primaryEdge);
      });
    }
  }

  test('no file of the wallet reads ColorManager.primary', () {
    final reads = [
      for (final f in Directory('lib/src/features/wallet').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        if (RegExp(r'ColorManager\.primary\b').hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(reads, isEmpty);
  });
}
