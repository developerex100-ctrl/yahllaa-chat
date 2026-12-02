import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/api.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/gift/data/model/send_gift_model.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';
import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';

class _Repo extends Fake implements GiftRepository {}

class _Uc extends SendGiftUC {
  _Uc() : super(_Repo());
  final calls = <GiftParameter>[];
  @override
  ResultFuture<BaseResponse<SendGiftModel>> call(GiftParameter params) async {
    calls.add(params);
    return const Right(BaseResponse<SendGiftModel>(success: true, message: 'ok', data: null));
  }
}

GiftSendRequest _tap({String? key}) => GiftSendRequest(
      giftId: '77',
      gift: null,
      count: '1',
      unitPrice: 5,
      pickedCount: 1,
      recipientIds: const ['42'],
      recipientNames: const ['a'],
      giftType: 'normal',
      myCoins: 1000,
      idempotencyKey: key,
    );

/// One key per tap: the request a tap makes carries it, and every send that request goes through (the gift route, the general send, the
/// map a moment or a reel reads) puts that same key in the header, so a repeat of the request is charged once and the next tap is a
/// new key.
void main() {
  late _Uc uc;

  setUp(() {
    uc = _Uc();
    di.registerSingleton<SendGiftUC>(uc);
    GiftSurfaceImpl.register();
  });

  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  test('each tap makes its own key', () {
    final keys = List.generate(5, (_) => _tap().idempotencyKey);
    expect(keys.toSet().length, 5);
    expect(keys.every((k) => k.isNotEmpty), isTrue);
  });

  test('sending the same request again (a retry) sends the same key; the next tap sends another', () async {
    final tap = _tap();
    await sendGift(contextId: '9', request: tap);
    await sendGift(contextId: '9', request: tap);
    final next = _tap();
    await sendGift(contextId: '9', request: next);

    expect(uc.calls[0].nonce, tap.idempotencyKey);
    expect(uc.calls[1].nonce, tap.idempotencyKey, reason: 'a retry of the same tap carries the same key, or the server charges twice');
    expect(uc.calls[2].nonce, next.idempotencyKey);
    expect(uc.calls[2].nonce, isNot(tap.idempotencyKey));
  });

  test('the general send takes the key of the request that goes through it', () async {
    await sendGiftAt(place: 'chat', placeId: '31', giftId: '77', count: '2', toUid: '5', idempotencyKey: 'tap-key-1');
    await sendGiftAt(place: 'chat', placeId: '31', giftId: '77', count: '2', toUid: '5', idempotencyKey: 'tap-key-1');

    expect(uc.calls.map((c) => c.nonce), ['tap-key-1', 'tap-key-1']);
    expect(uc.calls.first.place, 'chat');
  });

  test('a general send nobody gave a key to still sends one, and a different one each time', () async {
    await sendGiftAt(place: 'chat', placeId: '31', giftId: '77', count: '2', toUid: '5');
    await sendGiftAt(place: 'chat', placeId: '31', giftId: '77', count: '2', toUid: '5');

    expect(uc.calls[0].nonce, isNotEmpty);
    expect(uc.calls[1].nonce, isNot(uc.calls[0].nonce));
  });

  test('the place answer reads the key from its values', () async {
    await sendGiftAtAnswer({'place': 'chat', 'placeId': '31', 'giftId': '77', 'count': '2', 'toUid': '5', 'isBag': false, 'idempotencyKey': 'from-map'});

    expect(uc.calls.single.nonce, 'from-map');
  });

  test('the map a moment or a reel reads carries the key of the request', () {
    final tap = _tap();
    final map = PlaceGiftTransport.requestMap(tap);

    expect(map['idempotencyKey'], tap.idempotencyKey);
  });
}
