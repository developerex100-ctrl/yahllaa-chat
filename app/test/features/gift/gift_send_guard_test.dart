import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_affordability.dart';

/// THE GUARD IN FRONT OF A PAID GIFT SEND.
///
/// The gift sheet used to decide with one expression:
///
/// ```dart
/// if (unitPrice * pickedCount * recipientIds.length > myCoins && !isBag)
/// ```
///
/// Two things are wrong with it, and both are pinned here.
///
///  * EMPTY SELECTION PASSES. With nobody selected the left side is zero, and
///    `0 > myCoins` is false for every balance there is — so the one check in
///    front of a paid send waved through a send by a sender with no coins at
///    all. The selection really can be empty at that moment: the combo timer
///    (and `NormalCandy.dispose`) fires the send AFTER the tap that started it,
///    and the recipient row can deselect everybody in between.
///
///  * THE COMBO IS NOT PRICED. The wire carries `combo × picked` units per
///    recipient and the backend prices `price × num × recipients`, but the
///    check multiplied the picked count alone — a combo of ten was checked
///    against a tenth of its cost.
///
/// No money escaped either way: `GiftPayment::charge` debits inside a
/// conditional `di >= total` UPDATE and `toUid` is `required`, so the backend
/// refuses both cases. What escaped was the explanation — the sender got a raw
/// validation error, or a "go recharge" only after the round trip.
void main() {
  group('a send with no recipient is refused before it is priced', () {
    test('the empty selection is refused, not priced at zero', () {
      // The exact shape the old expression waved through: no recipient, no
      // coins, a gift that costs more than the sender has.
      expect(
        refuseGiftSend(
          unitPrice: 500,
          totalUnits: 1,
          recipientCount: 0,
          myCoins: 0,
          isBag: false,
        ),
        GiftSendRefusal.noRecipient,
      );

      // ...and this is what the old check computed for that same send.
      expect(500 * 1 * 0 > 0, isFalse, reason: 'zero cost is not affordability');
    });

    test('a bag send with no recipient is refused too', () {
      // The bag skips the COIN check, not the recipient one: `toUid` is
      // required whatever the gift is paid with.
      expect(
        refuseGiftSend(
          unitPrice: 0,
          totalUnits: 1,
          recipientCount: 0,
          myCoins: 999999,
          isBag: true,
        ),
        GiftSendRefusal.noRecipient,
      );
    });
  });

  group('the balance is checked against what the backend will charge', () {
    test('the combo multiplier is part of the cost', () {
      // 100 coins a unit, one picked, a combo of five, 400 in the wallet:
      // the backend charges 500. The old check priced this at 100 and let it
      // go.
      expect(
        refuseGiftSend(
          unitPrice: 100,
          totalUnits: 5,
          recipientCount: 1,
          myCoins: 400,
          isBag: false,
        ),
        GiftSendRefusal.insufficientCoins,
      );
    });

    test('every recipient is part of the cost', () {
      expect(
        refuseGiftSend(
          unitPrice: 100,
          totalUnits: 1,
          recipientCount: 3,
          myCoins: 250,
          isBag: false,
        ),
        GiftSendRefusal.insufficientCoins,
      );
    });

    test('exactly enough coins is enough', () {
      expect(
        refuseGiftSend(
          unitPrice: 100,
          totalUnits: 2,
          recipientCount: 3,
          myCoins: 600,
          isBag: false,
        ),
        isNull,
      );
    });

    test('a bag send is not weighed against the coin balance', () {
      expect(
        refuseGiftSend(
          unitPrice: 10000,
          totalUnits: 9,
          recipientCount: 2,
          myCoins: 0,
          isBag: true,
        ),
        isNull,
      );
    });
  });
}
