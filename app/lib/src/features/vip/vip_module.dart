import 'package:flutter/material.dart';
import '../../core/places/places.dart';
import 'vip_routes.dart';
import 'presentation/vip_page.dart';

class VipModule {
  static void register() {
    Places.registerRoutes(VipRoutes.routes);
    Places.register('profile.menu', (ctx) => ListTile(
      leading: const Icon(Icons.workspace_premium, color: Color(0xFFD9B46A)),
      title: const Text('VIP'),
      onTap: () => Navigator.of(ctx).pushNamed(VipRoutes.page),
    ));
    Places.register('tabs', (_) => const VipPageScreen());
  }
}
