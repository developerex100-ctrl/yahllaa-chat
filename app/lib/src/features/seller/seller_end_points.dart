import 'package:general/src/core/index.dart';

/// Alamat API seller di server (SellerApiController).
abstract final class SellerEndPoints {
  static const String status = "${EndPoints.baseURL}/seller/status";
  static const String send = "${EndPoints.baseURL}/seller/send";
}
