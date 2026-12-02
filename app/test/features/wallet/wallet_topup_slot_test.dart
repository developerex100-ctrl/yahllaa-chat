import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';

/// The wallet screen lists the extra ways to top up that features register,
/// and knows none of them.
void main() {
  tearDown(() {
    Places.clearPlace('wallet.topup');
    AppFeatures.reset();
  });

  PlaceEntry method(String id, int order,
          {String? feature, bool Function(BuildContext)? visible}) =>
      PlaceEntry(
          id: id,
          order: order,
          feature: feature,
          data: {
            'titleKey': id,
            'onTap': (_) {},
            if (visible != null) 'visible': visible,
          });

  test('no feature registered: no extra method', () {
    expect(Places.entries('wallet.topup'), isEmpty);
  });

  test('methods come in order and a closed feature loses its row', () {
    Places.register('wallet.topup', method('agency_charge', 20, feature: 'agency'));
    Places.register('wallet.topup', method('gateway_extra', 10));
    expect(Places.entries('wallet.topup').map((m) => m.id),
        ['gateway_extra', 'agency_charge']);
    AppFeatures.applyFromJson({'agency': {'enabled': false}});
    expect(Places.entries('wallet.topup').map((m) => m.id), ['gateway_extra']);
  });

  test('the extra condition is the wallet screen\'s call, per entry', () {
    Places.register('wallet.topup', method('agency_charge', 1, visible: (_) => false));
    final entry = Places.entries('wallet.topup').single;
    expect(entry.get<bool Function(BuildContext)>('visible')!(_Ctx()), isFalse);
  });
}

class _Ctx extends Fake implements BuildContext {}
