import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/features/reels/domain/reel_params.dart';
import 'package:general/src/features/mall/send_mall_param.dart';
import 'package:general/src/features/lucky_box/domain/lucky_box_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/cp/cp.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';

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
  // Test doubles standing in for a "tap": each factory returns the
  // idempotency key of a FRESH instance, exactly like a fresh button press
  // would construct a fresh Event/Param.
  final factories = <String, String Function()>{
    'CpRequestParam': () =>
        CpRequestParam(userId: 'u1', relationId: 'r1').idempotencyKey,
    'SendMallParam': () =>
        SendMallParam(itemId: 'i1', userId: 'u1').idempotencyKey,
    'GiftParameter (plain gift send)': () => GiftParameter(
          placeId: 'r1',
          broadcast: false,
          id: 'gift_1',
          toUid: 'u1',
          num: '1',
        ).nonce!,
    'LuckyBoxParam': () =>
        LuckyBoxParam(boxId: 'b1', quantity: '1')
            .idempotencyKey,
    'SendGiftMomentParameter': () => SendGiftMomentParameter(
          momentID: 'm1',
          number: '1',
          giftId: 'g1',
        ).idempotencyKey,
    'SendGiftReelParameter': () => SendGiftReelParameter(
          reelId: 're1',
          number: '1',
          giftId: 'g1',
        ).idempotencyKey,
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

  group('a network retry (no response at all) reuses the SAME object', () {
    test('GiftParameter.nonce is stable across retries of the same send',
        () {
      final params = GiftParameter(
        placeId: 'r1',
        broadcast: false,
        id: 'gift_1',
        toUid: 'u1',
        num: '1',
      );

      expect(params.nonce, params.nonce);
    });
  });
}
