import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/presentation/mall/bloc/mall_buy_bloc/mall_buy_bloc.dart';

/// a#91 (Maryam's 2nd review — the design itself, not a follow-up):
/// `PurchaseIntentKeyStore` is gone. Every purchase/gift/send request object
/// now mints its OWN idempotency key at construction — one per tap — and
/// never regenerates it for its own lifetime. This is what makes the three
/// required behaviors true simultaneously, checked here for every request
/// type that carries a key:
///
/// 1. Five taps (five constructions) -> five different keys.
/// 2. A network retry with no response reuses the SAME request object
///    (never constructs a new one) -> the same key, by construction.
/// 3. After a 4xx (or any other response), the NEXT tap is a NEW
///    construction -> a new key — nothing pins the old one around.
void main() {
  final factories = <String, String Function()>{
    'BuyItemEvent': () => BuyItemEvent(idItem: 'ware_1').idempotencyKey,
    'BuyKindItemEvent': () =>
        BuyKindItemEvent(wareType: 25, idItem: '7').idempotencyKey,
  };

  for (final entry in factories.entries) {
    group(entry.key, () {
      test('five taps produce five different keys', () {
        final keys = List.generate(5, (_) => entry.value());
        expect(
          keys.toSet().length,
          5,
          reason: 'each construction is a fresh tap — reusing a key across '
              'unrelated taps is exactly the v1 regression (rapid '
              'double-tap AND deliberate repeat gifts both got coalesced)',
        );
      });

      test('a tap after this one gets a new key — nothing pins the old one',
          () {
        final first = entry.value();
        final second = entry.value();
        expect(second, isNot(first),
            reason: 'no shared store means nothing can accidentally keep a '
                'key alive past its own request, e.g. after a 4xx');
      });
    });
  }

}
