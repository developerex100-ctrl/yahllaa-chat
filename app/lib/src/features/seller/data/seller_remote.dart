import 'package:general/src/core/index.dart';
import 'package:general/src/features/seller/seller_end_points.dart';

/// Keadaan seller menurut server: apakah user ini seller, berapa stok koinnya.
class SellerStatus {
  const SellerStatus({required this.isSeller, required this.stock, this.name});

  final bool isSeller;
  final int stock;
  final String? name;

  static SellerStatus fromJson(Object? raw) {
    final map = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final data = map['data'] is Map ? Map<String, dynamic>.from(map['data'] as Map) : map;

    final flag = data['is_seller'] ?? data['isSeller'] ?? data['seller'] ?? data['status'];
    final bool isSeller = flag == true || flag == 1 || flag == '1' || flag == 'seller';

    int number(Object? v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse('${v ?? ''}') ?? 0;
    }

    final stock = number(data['stock'] ?? data['coin_stock'] ?? data['coins'] ?? data['balance'] ?? data['coin_balance']);
    final name = data['name'] ?? data['nickname'];

    return SellerStatus(isSeller: isSeller, stock: stock, name: name is String ? name : null);
  }
}

/// Panggilan seller: cek status dan kirim koin ke user lewat ID.
class SellerRemote {
  SellerRemote(this._dio);

  final DioFactory _dio;

  Future<SellerStatus> status() async {
    final response = await _dio.get(SellerEndPoints.status);
    return SellerStatus.fromJson(response.data);
  }

  /// Mengirim [amount] koin ke user [userId]. Mengembalikan pesan server apa adanya.
  Future<String> send({required String userId, required int amount}) async {
    final response = await _dio.post(
      SellerEndPoints.send,
      data: {'user_id': userId, 'to_uid': userId, 'uid': userId, 'amount': amount, 'coins': amount},
    );
    final body = response.data;
    if (body is Map) {
      final message = body['message'] ?? body['msg'] ?? body['data'];
      if (message is String && message.isNotEmpty) return message;
    }
    return 'Koin terkirim.';
  }
}
