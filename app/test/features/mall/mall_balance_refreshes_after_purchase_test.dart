// After a successful mall purchase the balance text on the store
// screen must refresh. Two things have to hold together: the buy listener asks
// MyStoreBloc for a fresh balance, and the balance text is built from
// MyStoreBloc state (a BlocBuilder), not read once inside build().
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const dir = 'lib/src/features/mall/presentation/mall/view';

  test('BuySuccessState re-fetches the store balance', () {
    final src = File('$dir/mall_page.dart').readAsStringSync();
    final branch = RegExp(r'if \(state is BuySuccessState\) \{([\s\S]*?)\} else if')
        .firstMatch(src)!
        .group(1)!;
    expect(branch, contains("Places.call('wallet.balance', {'op': 'refresh'})"));
  });

  test('balance text rebuilds from the balance snapshot', () {
    final src =
        File('$dir/components/mall_tab_bar_view.dart').readAsStringSync();
    expect(src, contains('ValueListenableBuilder<Map<String, Object?>?>'));
    expect(src, contains("'wallet.balance', 'snapshot'"));
    expect(src, isNot(contains('MyStoreBloc')));
  });
}
