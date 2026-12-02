import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/wallet_balance.dart';

/// The wallet fills the menu page's `menu.refresh` place (not the old `mine.refresh`) and honours `onlyIfUnknown`.
void main() {
  tearDown(Places.clear);

  PlaceEntry balance(Map<String, Object?> snapshot, List<Map<String, Object?>> asked) => PlaceEntry(
        id: 'wallet',
        feature: 'wallet',
        data: {
          'snapshot': ValueNotifier<Map<String, Object?>?>(snapshot),
          'call': (Map<String, Object?> args) async {
            asked.add(args);
            return <String, Object?>{'ok': true};
          },
        },
      );

  Future<Map<String, Object?>?> callRefresh(Map<String, Object?> args) {
    final entry = walletMenuRefreshEntry();
    expect(entry.feature, 'wallet');
    return (entry.get<Future<Map<String, Object?>> Function(Map<String, Object?>)>('call'))!(args);
  }

  test('entry is shaped for menu.refresh: id wallet, feature wallet, a call', () {
    final entry = walletMenuRefreshEntry();
    expect(entry.id, 'wallet');
    expect(entry.get<Object>('call'), isNotNull);
  });

  test('onlyIfUnknown skips when the balance is loaded, refreshes when not', () async {
    final asked = <Map<String, Object?>>[];
    Places.register(walletBalancePlace, balance({'loaded': true}, asked));
    expect(await callRefresh({'onlyIfUnknown': true}), isEmpty);
    expect(asked, isEmpty);
    await callRefresh({});
    expect(asked, [{'op': 'refresh'}]);
    Places.clear();
    asked.clear();
    Places.register(walletBalancePlace, balance({'loaded': false}, asked));
    await callRefresh({'onlyIfUnknown': true});
    expect(asked, [{'op': 'refresh'}]);
  });
}
