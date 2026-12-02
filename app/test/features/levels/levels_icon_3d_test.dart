import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/widgets/image_widget.dart';
import 'package:general/src/features/levels/levels_assets.dart';
import 'package:general/src/features/levels/levels_module.dart';

void main() {
  testWidgets('the levels entry shows the 3D levels asset in every skin, square', (tester) async {
    const asset = 'lib/src/features/levels/assets/icons/levels.webp';
    expect(LevelsAssets.levels, asset);
    final builders = [
      levelsMenuEntry.iconBuilder,
      levelsMenuEntry.iconBuilders[ProfileMenuSkin('classic')]!,
    ];
    for (final b in builders) {
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) => b(c))));
      final img = tester.widget<ImageWidget>(find.byType(ImageWidget));
      expect(img.image, asset);
      expect(img.width, img.height);
    }
  });
}
