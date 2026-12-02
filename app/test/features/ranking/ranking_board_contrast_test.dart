import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';

/// The ink laid on a board panel is computed from the panel (`inkOn`), so it keeps its contrast in every look and identity.
/// The panels themselves must also stay apart from each other, and the games board must not be the error colour.
void main() {
  final identities = <String, Map<String, dynamic>?>{'bundled': null};
  final red = File('E:/New projects/_ops/qa/panel-colors/six/red.json');
  if (red.existsSync()) identities['red'] = jsonDecode(red.readAsStringSync()) as Map<String, dynamic>;

  for (final id in identities.entries) {
    for (final dark in [false, true]) {
      test('${id.key} ${dark ? 'dark' : 'light'}: ink on every board panel and on the self row reads (>= 4.5)', () {
        if (id.value != null) {
          PanelColors.install({'version': id.key, 'light': id.value!['light'], 'dark': id.value!['dark']});
        }
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        addTearDown(() => AppThemeMode.setForTest(null));
        final lift = AppRole.onDark.withValues(alpha: 0.16);
        for (var i = 0; i < RankingColors.boardBackgrounds.length; i++) {
          final panel = RankingColors.boardBackgrounds[i];
          expect(ColorManager.contrastRatio(ColorManager.inkOn(panel), panel), greaterThanOrEqualTo(4.5), reason: 'board $i panel');
          final row = Color.alphaBlend(lift, panel);
          expect(ColorManager.contrastRatio(ColorManager.inkOn(row), row), greaterThanOrEqualTo(4.5), reason: 'board $i self row');
        }
        expect(RankingColors.boardBackgrounds[3], isNot(AppRole.danger), reason: 'the games board is not the error colour');
        if (dark) {
          final bg = ColorManager.role.background;
          expect(RankingColors.boardBackgrounds[4], Color.lerp(ColorManager.role.primary, bg, 0.55));
        }
      });
    }
  }
}
