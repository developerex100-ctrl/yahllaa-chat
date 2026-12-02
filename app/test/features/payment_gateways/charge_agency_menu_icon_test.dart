// The charge-agency door draws its own 3D image from payment_gateways, not the
// wallet's coin icon, in every profile skin.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';

void main() {
  testWidgets('every skin shows the feature-owned image, untinted and square',
      (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));
    for (final skin in const [ProfileMenuSkin('header_art'), ProfileMenuSkin('classic'), ProfileMenuSkin('grid'), ProfileMenuSkin('chips')]) {
      final widget = chargeAgencyMenuEntry.iconIn(skin)(context);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));
      final img = tester.widget<Image>(find.byType(Image));
      final provider = img.image as AssetImage;
      expect(provider.assetName,
          'lib/src/features/payment_gateways/assets/icons/charge_agency.webp');
      expect(img.color, isNull);
      expect(img.width, img.height);
    }
  });
}
