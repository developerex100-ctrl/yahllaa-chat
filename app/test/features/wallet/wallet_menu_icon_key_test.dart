import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';
import 'package:general/src/features/wallet/wallet_module.dart' show walletMenuEntry;

/// The wallet row of the profile menu is an icon the panel may swap: the entry names its key (the one the server's feature.json declares)
/// and the picture bundled under it stays the default the panel's upload replaces.
void main() {
  test('the wallet menu row declares the panel icon key the server declares', () {
    expect(walletMenuEntry.iconKey, 'wallet.menu.icon');
  });

  test('the bundled default of that icon is a file of the app', () {
    expect(File(WalletAssets.walletIcon).existsSync(), isTrue);
  });
}
