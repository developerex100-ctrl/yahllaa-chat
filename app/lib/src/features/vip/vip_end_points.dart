import 'package:general/src/core/constants/end_points.dart';

/// The VIP calls. The base URL carries the /api segment (EndPoints.baseURL), so every path here is
/// absolute and resolves the same way the other features' endpoints do.
class VipEndPoints {
  static const String base = '${EndPoints.baseURL}/v1/vip';
  static const String page = base;
  static const String buy = '$base/buy';
  static const String gift = '$base/gift';
  static const String wear = '$base/wear';
  static const String toggle = '$base/switch';
  static const String gifts = '$base/gifts';
  static const String bag = '$base/bag';
  static const String settings = '$base/settings';
}
