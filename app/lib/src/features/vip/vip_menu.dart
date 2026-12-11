import 'package:flutter/material.dart';

import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/vip/presentation/vip_page.dart';

/// The VIP Center row of the profile menu: the seven levels, what each one wears, and the switches.
/// The feature slug `vip` can close it from App Features.
final ProfileMenuEntry vipMenuEntry = ProfileMenuEntry(
  id: 'vip',
  order: 48,
  feature: 'vipcenter',
  titleKey: 'VIP Center',
  iconBuilder: (_) => const Icon(Icons.workspace_premium, size: 24),
  onTap: (context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const VipPageScreen()),
  ),
);
