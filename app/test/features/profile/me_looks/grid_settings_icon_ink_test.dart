// The About us / Settings / Block list rows of the grid look drew their icon in `AppRole.shadow(0.6)`, a translucent black: it vanished on the
// dark card. The icon is the theme's secondary ink, the one the chips look uses, and it reads 3:1 on the card in every identity, both looks.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/me_looks/grid/grid_settings_section.dart';

import '../../../core/ui/conversation_kit_helpers.dart';
import '../../../core/ui/identity_roles.dart';

void main() {
  forEveryIdentity('the icons of the settings rows are the secondary ink and read 3:1 on the card', (tester, identity, look) async {
    await tester.pumpWidget(kitHost(const SingleChildScrollView(child: GridSettingsSection())));
    await tester.pump();
    for (final icon in [Icons.info_outline, Icons.settings_outlined]) {
      final color = tester.widget<Icon>(find.byIcon(icon)).color!;
      expect(color, ColorManager.secondaryText, reason: '$icon is the theme secondary ink ($identity, ${look.name})');
      final seen = Color.alphaBlend(color, ColorManager.surfaceCardColor);
      expect(contrast(seen, ColorManager.surfaceCardColor), greaterThanOrEqualTo(3.0), reason: '$icon on the card ($identity, ${look.name})');
    }
  });
}
