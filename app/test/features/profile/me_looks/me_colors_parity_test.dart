import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/me_looks/me_colors.dart';

/// The default panel answer paints the "me" looks with the palette's own coin gold, VIP and wealth golds, in both modes.
void main() {
  tearDown(() => AppThemeMode.setForTest(null));

  const golds = {
    ThemeChoice.light: [Color(0xFFFDD14F), Color(0xFFEDA20D)],
    ThemeChoice.dark: [Color(0xFFFDD14F), Color(0xFFECA20D)],
  };

  for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
    test('default values equal the palette in ${mode.name}', () {
      AppThemeMode.setForTest(mode);
      expect(MeColors.coinGradient, golds[mode]);
      expect(MeColors.vipGoldGradient, const [Color(0xFFFBE58E), Color(0xFFF49F0B)]);
      expect(MeColors.wealthGradient, const [Color(0xFFF98F39), Color(0xFFF76917)]);
    });
  }

  test('a panel answer moves the gold', () {
    PanelColors.install({'version': 'p1',
      'light': {'gold': '#112233'},
      'dark': {'gold': '#112233'},
    });
    AppThemeMode.setForTest(ThemeChoice.light);
    expect(MeColors.coinGradient.first, const Color(0xFF112233));
    expect(MeColors.coinGradient.last, const Color(0xFFEDA20D));
  });
}
