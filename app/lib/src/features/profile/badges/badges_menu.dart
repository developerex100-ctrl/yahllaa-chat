import 'package:flutter/material.dart';

import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/profile/badges/badges_page.dart';

/// The My Badges row of the profile menu: the badges this user holds, which of them show next to
/// their name, and in what order. The feature slug `lencana` can close it from App Features.
final ProfileMenuEntry badgesMenuEntry = ProfileMenuEntry(
  id: 'badges',
  order: 47,
  feature: 'lencana',
  titleKey: 'My Badges',
  iconBuilder: (_) => const Icon(Icons.workspace_premium_outlined, size: 24),
  onTap: (context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const BadgesPage()),
  ),
);
