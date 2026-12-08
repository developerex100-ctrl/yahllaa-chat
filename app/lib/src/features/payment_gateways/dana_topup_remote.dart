import 'package:general/src/core/index.dart';

/// Permintaan topup DANA manual: dibuat saat pembeli menekan "Buka aplikasi DANA",
/// lalu disetujui atau ditolak developer di panel. Koin hanya masuk setelah disetujui.
class DanaTopupRemote {
  DanaTopupRemote(this._dio);

  final DioFactory _dio;

  String get _base => '${EndPoints.baseURL}/dana-request';

  /// Mengirim satu permintaan untuk [amount] rupiah. Mengembalikan statusnya (pending/approved/rejected).
  Future<String?> request({required int amount, String? link}) async {
    final response = await _dio.post(_base, data: {
      'amount': amount,
      if (link != null && link.isNotEmpty) 'link': link,
    });
    final body = response.data;
    if (body is Map) {
      final data = body['data'];
      if (data is Map && data['status'] != null) return data['status'].toString();
    }
    return 'pending';
  }

  /// Status permintaan terakhir milik user ini.
  Future<String?> status() async {
    final response = await _dio.get('$_base/mine');
    final body = response.data;
    if (body is Map && body['data'] is List) {
      final list = body['data'] as List;
      if (list.isNotEmpty && list.first is Map) {
        return (list.first as Map)['status']?.toString();
      }
    }
    return null;
  }
}
