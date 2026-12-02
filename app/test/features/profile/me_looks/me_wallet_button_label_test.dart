import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The wallet strip of the header-art look is the MeWalletRow (measured in me_wallet_button_test.dart) and its button says "View wallet", its own key in the
/// profile's @app texts. It used to say `Check`, the check-in text of Naqi in the same namespace.
void main() {
  test('the header art draws the wallet strip with MeStrings.viewWallet, never the key Check, and the label sits in a FittedBox', () {
    final page = File('lib/src/features/profile/me_looks/header_art/header_art_page.dart').readAsStringSync();
    final at = page.indexOf('MeWalletRow(');
    expect(at, greaterThan(0));
    final strip = page.substring(at, at + 300);
    expect(strip, contains('buttonLabel: MeStrings.viewWallet'));
    expect(strip, contains("Places.call('wallet.open'"));
    expect(strip, isNot(contains('"Check"')));

    final button = File('lib/src/features/profile/me_looks/header_art/me_wallet_button.dart').readAsStringSync();
    expect(button, contains('FittedBox('));
    expect(button, contains('BoxFit.scaleDown'));
    expect(File('lib/src/features/profile/me_looks/me_strings.dart').readAsStringSync(), contains('viewWallet = "View wallet"'));
  });
}
