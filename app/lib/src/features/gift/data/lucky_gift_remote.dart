import 'package:general/src/core/index.dart';

/// Reads what the server paid on the sender's newest lucky round. The roll happens on the server,
/// inside the gift send, so nothing here can decide or move a coin.
class LuckyGiftRemote {
  LuckyGiftRemote(this.dioFactory);

  final DioFactory dioFactory;

  static const String _last = '${EndPoints.baseURL}/lucky/last';

  Future<Map<String, dynamic>?> last() async {
    try {
      final response = await dioFactory.get(_last);
      final body = response.data;
      if (body is Map && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data'] as Map);
      }
    } catch (_) {
      // A lucky gift that cannot be read back is not worth a failed gift: the coins are already paid.
    }

    return null;
  }
}
