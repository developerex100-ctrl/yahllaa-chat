import 'package:general/src/core/index.dart';
import '../vip_end_points.dart';
import 'vip_models.dart';

/// The VIP calls of the app: the page of every level, buying, gifting, wearing a level and switching a privilege.
class VipApi {
  DioFactory get _dio => di<DioFactory>();

  Map _data(dynamic response) {
    final body = response.data;
    final inner = body is Map ? body['data'] : null;
    return ((inner ?? body) as Map);
  }

  Future<VipPage> page() async => VipPage.fromJson(_data(await _dio.get(VipEndPoints.page)));

  Future<String> buy(int level) async {
    final res = await _dio.post(VipEndPoints.buy, data: {'level': level});
    return '${(res.data as Map)['message'] ?? ''}';
  }

  Future<String> gift(int level, int toUserId) async {
    final res = await _dio.post(VipEndPoints.gift, data: {'level': level, 'user_id': toUserId});
    return '${(res.data as Map)['message'] ?? ''}';
  }

  Future<void> wear(int level) => _dio.post(VipEndPoints.wear, data: {'level': level});

  Future<void> toggle(int level, int kind, bool on) => _dio.post(VipEndPoints.toggle, data: {'level': level, 'kind': kind, 'on': on});

  List _list(dynamic body) {
    final inner = body is Map ? body['data'] : null;
    return inner is List ? inner : const [];
  }

  Future<List<VipGiftRow>> gifts() async =>
      [for (final e in _list((await _dio.get(VipEndPoints.gifts)).data)) VipGiftRow.fromJson(e as Map)];

  Future<List<VipBagRow>> bag() async =>
      [for (final e in _list((await _dio.get(VipEndPoints.bag)).data)) VipBagRow.fromJson(e as Map)];

  Future<VipSettings> settings() async => VipSettings.fromJson(_data(await _dio.get(VipEndPoints.settings)));
}
