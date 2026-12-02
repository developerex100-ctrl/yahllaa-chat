// Owner 2026-11-05: a gift goes by the small id (users.id) of the person picked, which never changes and never repeats. The number drawn on
// his name (the public ID, a worn special ID) is for finding him only. The bag sent `user.uidText` (that drawn number) under the key `touid`;
// it sends the id under `to_user_id` now.
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/utils/cache/secure_token_store.dart';
import 'package:general/src/features/mall/bag_params.dart';
import 'package:general/src/features/mall/data/data_source/bag_remote_data_source.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/send_mall_param.dart';

import '../../support/recording_adapter.dart';

Future<void> _token(String token) async {
  try {
    await SecureTokenStore.savePrimaryToken(token);
  } catch (_) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  storeGiftTests();
  setUp(() => _token('t'));
  tearDown(() async {
    Places.clear();
    await _token('');
  });

  // user 5001 shows the number 5000 (a worn special ID); the person whose small id is 5000 is somebody else
  const picked = UserEntity(id: 5001, extras: UserExtras({'uid': '5000'}));
  const item = MyBagEntity(id: 77, targetId: 9, isUsed: false, use: false);

  test('the bag sends the id of the person picked, not the number drawn on his name', () {
    Places.register(
      publicIdPlace,
      PlaceEntry(id: 'uid', feature: 'special_id', data: {
        'identity': (UserExtras e) => e.text('uid'),
        'shown': (UserExtras e) => e.text('uid'),
      }),
    );
    expect(picked.uidText, '5000', reason: 'the drawn number really is 5000 here: the test builds the shape that was broken');

    final param = BagTabBarView.sendParamOf(item, picked);

    expect(param.userId, '5001');
    expect(param.itemId, '77');
    expect(param.targetId, '9');
  });

  test('a person with no id sends nothing the server could take for one', () {
    expect(BagTabBarView.sendParamOf(item, const UserEntity()).userId, '');
  });

  test('the request carries to_user_id with the id, and no touid', () async {
    final adapter = RecordingAdapter(body: {'success': true, 'message': 'ok'});
    DioFactory.cacheStore = MemCacheStore();
    final factory = DioFactory.forTest()..dio.httpClientAdapter = adapter;

    await BagRemoteDataSourceImp(factory).sendItemFromBag(param: BagTabBarView.sendParamOf(item, picked));

    final body = adapter.bodies.single as Map;
    expect(body['to_user_id'], '5001');
    expect(body['pack_id'], '77');
    expect(body.containsKey('touid'), isFalse);
  });
}

void storeGiftTests() {
  test('the store sends the id of the person picked, not the number drawn on his name', () {
    Places.register(
      publicIdPlace,
      PlaceEntry(id: 'uid', feature: 'special_id', data: {
        'identity': (UserExtras e) => e.text('uid'),
        'shown': (UserExtras e) => e.text('uid'),
      }),
    );
    const picked = UserEntity(id: 5001, extras: UserExtras({'uid': '5000'}));
    expect(picked.uidText, '5000');

    final param = SendMallParam.to('12', picked);

    expect(param.userId, '5001');
    expect(param.itemId, '12');
    expect(SendMallParam.to('12', const UserEntity()).userId, '');
  });
}
