import 'package:flutter/material.dart';

import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/profile/seller/seller_page.dart';
import 'package:general/src/features/profile/seller/seller_status.dart';

/// The seller door in the profile menu. It is drawn only for a user the panel
/// made a seller ([SellerStatus]), and the feature slug `seller` can close it
/// for everybody from App Features.
final ProfileMenuEntry sellerMenuEntry = ProfileMenuEntry(
  id: 'seller',
  order: 46,
  feature: 'seller',
  titleKey: 'Seller',
  iconBuilder: (_) => const Icon(Icons.storefront_outlined, size: 24),
  visible: (_) => SellerStatus.instance.isSeller,
  onTap: (context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const SellerPage()),
  ),
);
