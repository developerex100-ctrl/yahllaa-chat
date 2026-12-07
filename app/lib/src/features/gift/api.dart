library gift_api;

import 'dart:async';

import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/gift/lucky_gift_win.dart';
import 'package:general/src/features/gift/domain/gift_lucky_port.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';

export 'package:general/src/features/gift/domain/gift_transport.dart';
export 'package:general/src/features/gift/presentation/messages/gift_chat_line.dart';
export 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
export 'package:general/src/features/animated_media/clip_outcome_signal.dart';

/// True while the gifts feature is installed (its module filled the `gift.open` action). A place that draws a gift entry
/// point checks this and draws nothing without it.
bool get giftsInstalled => Places.entries('gift.open').isNotEmpty;

/// Sends one gift from [request] to the place [contextId] (the id the server
/// charges the gift to). Returns the receipt, or a failure; it never throws.
/// Without the gifts feature, or without its endpoint registered, nothing is
/// charged and the result is a `Left`.
ResultFuture<GiftSendReceipt> sendGift({
  required String contextId,
  required GiftSendRequest request,
  String? target,
}) =>
    _send(
      giftId: request.giftId,
      count: request.count,
      toUid: request.recipientIds.join(','),
      isBag: request.isBag,
      placeId: contextId,
      destination: target,
      idempotencyKey: request.idempotencyKey,
    );

/// Sends one gift through the server's general send (`gifts/v2/send`): [place] is the kind of place the server knows
/// (`chat`...), [placeId] its id there and [toUid] the one receiver. Same contract as [sendGift]: a receipt or a failure, never a
/// throw, and nothing charged without the gifts feature.
ResultFuture<GiftSendReceipt> sendGiftAt({
  required String place,
  required String placeId,
  required String giftId,
  required String count,
  required String toUid,
  bool isBag = false,
  String? idempotencyKey,
}) =>
    _send(
      giftId: giftId,
      count: count,
      toUid: toUid,
      isBag: isBag,
      placeId: placeId,
      place: place,
      idempotencyKey: idempotencyKey,
    );
ResultFuture<GiftSendReceipt> _send({
  required String giftId,
  required String count,
  required String toUid,
  required bool isBag,
  required String placeId,
  String? destination,
  String? place,
  String? idempotencyKey,
  bool drawAtTap = false,
}) async {
  if (!giftsInstalled) return const Left(NetworkExceptions());
  if (!di.isRegistered<SendGiftUC>()) return const Left(NetworkExceptions());

  // "Beri terus" draws at the finger, not at the answer: the gift is already thrown to the seat
  // while the request is still travelling, so the press and the flight are one movement.
  if (drawAtTap) GiftLucky.port?.fly(image: '');
  final result = await di<SendGiftUC>()(
    GiftParameter(
      placeId: placeId,
      id: giftId,
      toUid: toUid,
      num: count,
      broadcast: false,
      giftType: isBag ? TypeGift.bag.value : null,
      destination: destination,
      place: place,
      nonce: idempotencyKey,
    ),
  );
  return result.fold(
    (failure) => Left(failure),
    (response) {
      // The gift is charged and committed: if the owner marked it lucky the server has just rolled,
      // so ask what it paid. Fire and forget: a slow read must never hold up the send.
      unawaited(
        announceLuckyWin(
          // "Beri terus" sends the same gift again through this same endpoint, so the panel and the
          // card can never disagree about what a gift costs. No idempotency key on a repeat: every
          // press is a new, deliberate send.
          again: () async {
            await _send(
              giftId: giftId,
              count: count,
              toUid: toUid,
              isBag: isBag,
              placeId: placeId,
              destination: destination,
              place: place,
              drawAtTap: true,
            );
          },
        ),
      );
      return Right(
        GiftSendReceipt(
          response.message,
          frameId: response.data?.data?.frameId,
          placeTotal: response.data?.data?.placeTotal,
        ),
      );
    },
  );
}

/// The `gift.send_at` place's answer, in plain values for a place that knows no gift type (the chat): `args` are `place`, `placeId`,
/// `giftId`, `count`, `toUid` and `isBag`; the answer is `{message}` or `{failure}` (what a transport's custom send returns).
Future<Map<String, Object?>> sendGiftAtAnswer(Map<String, Object?> args) async {
  final result = await sendGiftAt(
    place: '${args['place']}',
    placeId: '${args['placeId']}',
    giftId: '${args['giftId']}',
    count: '${args['count']}',
    toUid: '${args['toUid']}',
    isBag: args['isBag'] == true,
    idempotencyKey: args['idempotencyKey'] as String?,
  );
  return result.fold(
    (failure) => <String, Object?>{'failure': failure},
    (receipt) => <String, Object?>{'message': receipt.message},
  );
}
