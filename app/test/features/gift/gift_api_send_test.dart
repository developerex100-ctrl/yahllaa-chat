import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/core/base/places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/api.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/gift/data/model/send_gift_model.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';

class _Repo extends Fake implements GiftRepository {}

class _Uc extends SendGiftUC {
  _Uc() : super(_Repo());
  final calls = <GiftParameter>[];
  @override
  ResultFuture<BaseResponse<SendGiftModel>> call(GiftParameter params) async {
    calls.add(params);
    return const Right(
        BaseResponse<SendGiftModel>(success: true, message: 'ok', data: null));
  }
}

GiftSendRequest _request() => GiftSendRequest(
      giftId: '77',
      gift: null,
      count: '1',
      unitPrice: 5,
      pickedCount: 1,
      recipientIds: const ['42'],
      recipientNames: const ['a'],
      giftType: 'normal',
      myCoins: 1000,
    );

void main() {
  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  test('not installed: Left, endpoint never called, giftsInstalled false',
      () async {
    final uc = _Uc();
    di.registerSingleton<SendGiftUC>(uc);
    expect(giftsInstalled, isFalse);
    final r = await sendGift(contextId: '9', request: _request());
    expect(r.isLeft(), isTrue);
    expect(uc.calls, isEmpty);
  });

  test('installed: charges the context id through the endpoint', () async {
    final uc = _Uc();
    di.registerSingleton<SendGiftUC>(uc);
    GiftSurfaceImpl.register();
    expect(giftsInstalled, isTrue);
    final r = await sendGift(contextId: '9', request: _request());
    expect(r.isRight(), isTrue);
    expect(uc.calls.single.placeId, '9');
  });

  test('installed but endpoint unregistered: Left, no throw', () async {
    GiftSurfaceImpl.register();
    final r = await sendGift(contextId: '9', request: _request());
    expect(r.isLeft(), isTrue);
  });

  test('the contract types are reachable from api.dart alone', () {
    expect(_request().giftId, '77');
    expect(noRecipientUpdates, isNotNull);
    expect(const GiftRecipient(id: '1', name: 'a').id, '1');
  });
}
