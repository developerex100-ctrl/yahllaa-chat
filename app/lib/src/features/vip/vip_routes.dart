import 'package:flutter/material.dart';
import 'presentation/vip_page.dart';

class VipRoutes {
  static const page = '/vip';
  static Map<String, WidgetBuilder> get routes => {page: (_) => const VipPageScreen()};
}
