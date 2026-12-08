import 'package:general/src/core/index.dart';

/// Endpoints owned by the lucky cashback add-on (server: `Modules/LuckyCashback/Routes/api.php`).
abstract final class LuckyCashbackEndPoints {
  static const String config = "${EndPoints.baseURL}/lucky-cashback/config";
  static const String send = "${EndPoints.baseURL}/lucky-cashback/send";
  static const String history = "${EndPoints.baseURL}/lucky-cashback/history";
}
