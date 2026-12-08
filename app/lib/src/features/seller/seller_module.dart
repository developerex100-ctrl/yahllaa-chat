import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'package:general/src/core/base/feature_module.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/seller/data/seller_remote.dart';
import 'package:general/src/features/seller/presentation/seller_screen.dart';
import 'package:general/src/features/seller/seller_session.dart';

/// Alamat layar seller di router.
abstract final class SellerRoutes {
  static const String screen = '/seller';
}

/// Baris "Seller" di menu Profil. Hanya tampil untuk user yang terdaftar seller.
final ProfileMenuEntry sellerMenuEntry = ProfileMenuEntry(
  id: 'seller',
  order: 45,
  feature: 'seller',
  titleKey: 'Seller',
  iconBuilder: (_) => const Icon(Icons.storefront_outlined, size: 25),
  visible: (_) => SellerSession.isSeller,
  onTap: (context) => Navigator.pushNamed(context, SellerRoutes.screen),
);

/// Fitur seller: satu baris menu dan satu layar isi koin.
class SellerModule implements FeatureModule {
  @override
  void registerDependencies(GetIt di) {
    di.registerLazySingleton(() => SellerRemote(di()));
    profileMenuEntries.register(sellerMenuEntry);

    SellerSession.refresh(di<SellerRemote>());
    Timer.periodic(const Duration(minutes: 1), (_) => SellerSession.refresh(di<SellerRemote>()));
  }

  @override
  Route<dynamic>? generateRoute(RouteSettings settings) {
    if (settings.name == SellerRoutes.screen) {
      return MaterialPageRoute<void>(builder: (_) => const SellerScreen());
    }
    return null;
  }
}
