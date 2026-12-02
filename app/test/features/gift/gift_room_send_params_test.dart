import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/core/base/places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/gift/api.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';
import 'package:general/src/features/gift/data/model/send_gift_model.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';

class _Repo extends Fake implements GiftRepository {}

class _Uc extends SendGiftUC {
  _Uc(this.answer) : super(_Repo());

  final Either<NetworkExceptions, BaseResponse<SendGiftModel>> answer;
  final calls = <GiftParameter>[];

  @override
  ResultFuture<BaseResponse<SendGiftModel>> call(GiftParameter params) async {
    calls.add(params);
    return answer;
  }
}

GiftSendRequest _request({String giftType = 'normal'}) => GiftSendRequest(
      giftId: '77',
      gift: null,
      count: '3',
      unitPrice: 5,
      pickedCount: 3,
      recipientIds: const ['42', '43', '44'],
      recipientNames: const ['a', 'b', 'c'],
      giftType: giftType,
      myCoins: 100000,
    );

/// The room gift endpoint behind the base port is called with exactly what the
/// audio room's own transport sends: the room id it was given, the gift, the
/// recipients joined by a comma, the count, never "broadcast to room", and the
/// bag flag only for a bag send. The receipt keeps the frame id and the
/// room's running total the self-heal watchdog depends on.
void main() {
  setUp(GiftSurfaceImpl.register);
  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  test('every field of the request reaches the endpoint unchanged', () async {
    final uc = _Uc(const Right(BaseResponse<SendGiftModel>(
        success: true, message: 'ok', data: null)));
    di.registerSingleton<SendGiftUC>(uc);

    await sendGift(contextId: '4021', request: _request());

    final p = uc.calls.single;
    expect(p.placeId, '4021');
    expect(p.id, '77');
    expect(p.toUid, '42,43,44');
    expect(p.num, '3');
    expect(p.broadcast, isFalse);
    expect(p.giftType, isNull);
  });

  test('a bag send carries the bag flag', () async {
    final uc = _Uc(const Right(BaseResponse<SendGiftModel>(
        success: true, message: 'ok', data: null)));
    di.registerSingleton<SendGiftUC>(uc);

    await sendGift(
        contextId: '1', request: _request(giftType: 'bag'));

    expect(uc.calls.single.giftType, TypeGift.bag.value);
  });

  test('the receipt keeps the message, the frame id and the room total',
      () async {
    di.registerSingleton<SendGiftUC>(_Uc(const Right(
        BaseResponse<SendGiftModel>(
            success: true,
            message: 'sent',
            data: SendGiftModel(
                success: true,
                message: 'sent',
                data: SendGiftDataModel(
                    ids: [1], frameId: 'f9', placeTotal: '500'))))));

    final result =
        await sendGift(contextId: '1', request: _request());

    final receipt = result.getOrElse(() => throw StateError('failed'));
    expect(receipt.message, 'sent');
    expect(receipt.frameId, 'f9');
    expect(receipt.placeTotal, '500');
  });

  test('a failure from the endpoint comes back as a failure', () async {
    di.registerSingleton<SendGiftUC>(_Uc(const Left(NetworkExceptions())));

    final result =
        await sendGift(contextId: '1', request: _request());

    expect(result.isLeft(), isTrue);
  });

  test('without the room module (no endpoint registered) it fails, not throws',
      () async {
    final result =
        await sendGift(contextId: '1', request: _request());

    expect(result.isLeft(), isTrue);
  });
}
