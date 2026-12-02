import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The wallet screen is coins and the user diamonds. The host's dollars, their
/// transaction history and the charge rates behind them belong to the agencies
/// feature and live in the agency page (owner, 2026-11-14), so nothing under
/// features/wallet may carry them or reach into features/agency for them.
void main() {
  final files = Directory('lib/src/features/wallet')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the profits tab, its history screen and the charge rates are not in the wallet', () {
    final names = files.map((f) => f.path.split(RegExp(r'[\/]')).last).toSet();
    for (final gone in [
      'dollars_view.dart',
      'wallet_log_screen.dart',
      'wallet_shared_widgets.dart',
      'charge_rates_model.dart',
      'charge_rates_entity.dart',
      'get_charge_rates_use_case.dart',
      'charge_rates_bloc.dart',
    ]) {
      expect(names, isNot(contains(gone)), reason: '$gone moved to the agencies feature');
    }
  });

  test('no wallet file mentions the profits tab or the charge rates', () {
    final hits = <String>[];
    for (final f in files) {
      final src = f.readAsStringSync();
      if (RegExp(r'DollarsView|WalletLogScreen|ChargeRates|getChargeRates|StringManager\.profits').hasMatch(src)) {
        hits.add(f.path);
      }
    }
    expect(hits, isEmpty);
  });

  test('the wallet owns one tab (coins); every other comes from the wallet.tab place', () {
    final bar = File('lib/src/features/wallet/presentation/view/components/coins_tab_bar_view.dart').readAsStringSync();
    expect(bar, isNot(contains('Dollars')));
    expect(bar, contains('WalletTabs.bodies'));
    final tabs = File('lib/src/features/wallet/presentation/view/components/wallet_tabs.dart').readAsStringSync();
    expect(tabs, contains('static const int baseCount = 1;'));
    expect(tabs, contains('WalletTabEntry.registered'));
  });
}
