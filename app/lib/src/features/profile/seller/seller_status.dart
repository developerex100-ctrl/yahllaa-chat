import 'package:flutter/foundation.dart';

import 'package:general/src/core/index.dart';
import 'package:general/src/core/constants/end_points.dart';

/// Whether the signed-in user is a coin seller, and the stock the panel gave
/// them. The seller row of the profile menu appears only for a seller, so the
/// answer is fetched once and shared: [ensure] is cheap after the first load.
class SellerStatus extends ChangeNotifier {
  SellerStatus._();

  static final SellerStatus instance = SellerStatus._();

  bool _isSeller = false;
  bool _loaded = false;
  int _stock = 0;
  int _limit = 0;

  bool get isSeller => _isSeller;
  bool get loaded => _loaded;
  int get stock => _stock;
  int get limit => _limit;

  /// Fetches the status the first time; later calls do nothing (use [refresh]).
  Future<void> ensure() async {
    if (_loaded) return;
    await refresh();
  }

  Future<void> refresh() async {
    try {
      final response = await di<DioFactory>().get('${EndPoints.baseURL}/seller/status');
      final data = response.data;
      if (data is Map) {
        final seller = data['seller'];
        _isSeller = seller == 1 || seller == true || seller == '1';
        _stock = int.tryParse('${data['stock'] ?? 0}') ?? 0;
        _limit = int.tryParse('${data['limit'] ?? 0}') ?? 0;
      }
    } catch (_) {
      // A server that does not answer leaves the row hidden; the page itself
      // shows the reason when opened.
    }
    _loaded = true;
    notifyListeners();
  }

  /// Forgets what was loaded (sign out): the next [ensure] asks again.
  void clear() {
    _isSeller = false;
    _loaded = false;
    _stock = 0;
    _limit = 0;
    notifyListeners();
  }
}
