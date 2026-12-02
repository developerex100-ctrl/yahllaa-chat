import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/widgets/image_widget.dart';
import 'package:general/src/features/wallet/wallet_module.dart' show walletMenuEntry;

/// The profile menu's wallet row shows the 3D `wallet.webp`, square, untinted.
void main() {
  testWidgets('wallet menu icon is the 3D wallet.webp, square and untinted', (tester) async {
    late Widget icon;
    await tester.pumpWidget(Builder(builder: (context) {
      icon = walletMenuEntry.iconBuilder(context);
      return const SizedBox();
    }));
    final image = icon as ImageWidget;
    expect(image.image, 'lib/src/features/wallet/assets/icons/wallet.webp');
    expect(image.width, image.height);
    expect(image.color, isNull);
  });
}
