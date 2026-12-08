import 'package:general/src/features/seller/data/seller_remote.dart';

/// Apakah user yang sedang masuk terdaftar sebagai seller. Diisi dari server
/// (GET seller/status) saat modul dimuat dan diperbarui berkala.
abstract final class SellerSession {
  static bool isSeller = false;

  static Future<void> refresh(SellerRemote remote) async {
    try {
      final status = await remote.status();
      isSeller = status.isSeller;
    } catch (_) {
      // Diam: server yang tidak menjawab tidak boleh memunculkan baris seller.
    }
  }
}
