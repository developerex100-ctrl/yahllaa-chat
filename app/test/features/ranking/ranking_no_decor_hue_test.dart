import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import '../../support/panel_colors_fixture.dart';

/// Gold, amber, orange and the status reds and greens mean something (a coin, a VIP, an error, a success). On a ranking
/// board they were paint: a gold page, an orange glow, an amber figure that no identity could change (owner, 11-04:
/// "the green and the gold: make them take the app's colours"). The boards read the panel's own colours; the one dark
/// column the feature reads is the colour under the board pictures (`RankingColors.underArt`) and the ink over the home
/// carousel's light pictures (`RankingColors.carouselInk`), both in ranking_colors.dart.
void main() {
  const hueRoles = [
    'gold', 'goldDeep', 'amber', 'amberDeep', 'orange', 'orangeDeep', 'signal',
    'danger', 'dangerText', 'dangerInk', 'success', 'successText', 'successInk', 'warning', 'info',
  ];
  const hueKeys = [
    'gold', 'gold_deep', 'amber', 'amber_deep', 'orange', 'orange_deep', 'signal',
    'danger', 'danger_ink', 'success', 'success_ink', 'warning', 'info',
  ];

  // A hue role read as a getter (`AppRole.gold`, `_r.orangeDeep`, `ColorManager.role.signal`) or by its panel key.
  final hue = RegExp([
    r'\b(?:AppRole|ColorManager\.role|PanelPalette|palette|role|_r)\.(?:', hueRoles.join('|'), r')\b',
    r"|\[\s*'(?:", hueKeys.join('|'), r")'\s*\]",
  ].join());
  // The dark column read from a light screen: only `underArt` and `carouselInk` may, once each, in ranking_colors.dart.
  final darkColumn = RegExp(
    r'\bAppRole\.(?:fixedDarkBg|fixedDarkSurface|fixedDarkBorder|fixedDarkText|fixedDarkTextSecondary|fixedAccent)\b|\bPanelColors\.of\(',
  );

  String code(String line) => line.split('//').first;

  List<File> sources() => [
        for (final f in Directory('lib/src/features/ranking').listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart')) f,
      ];

  test('the scan sees every way of reading a hue role, and lets the app colours through', () {
    for (final bad in [
      'AppRole.gold', 'AppRole.orangeDeep', '_r.amber', 'ColorManager.role.signal', 'role.goldDeep', 'AppRole.info',
      "_r['gold_deep']", 'AppRole.successText', 'AppRole.dangerText',
    ]) {
      expect(hue.hasMatch(bad), isTrue, reason: bad);
    }
    for (final ok in ['AppRole.accent', 'AppRole.onAccent', '_r.glow1', '_r.primary', '_r.backdropTop', 'AppRole.onDark']) {
      expect(hue.hasMatch(ok), isFalse, reason: ok);
    }
    expect(darkColumn.hasMatch('AppRole.fixedDarkBg'), isTrue);
    expect(darkColumn.hasMatch('PanelColors.of(Brightness.dark)'), isTrue);
    expect(darkColumn.hasMatch('AppRole.surface'), isFalse);
  });

  test('no file under features/ranking reads a hue role: the boards take the app colours', () {
    final hits = <String>[];
    for (final f in sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (hue.hasMatch(code(lines[i]))) hits.add('${f.path}:${i + 1}  ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: 'a hue role is a meaning (coin, VIP, error), not a board colour:\n${hits.join('\n')}');
  });

  test('the dark column is read in two places only: underArt (under the pictures) and carouselInk (over the carousel\'s)', () {
    final hits = <String>[];
    var reads = 0;
    for (final f in sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!darkColumn.hasMatch(code(lines[i]))) continue;
        final isAllowed = f.path.replaceAll('\\', '/').endsWith('features/ranking/ranking_colors.dart') &&
            ((lines[i].contains('underArt') || lines[i].contains('carouselInk')) && lines[i].contains('AppRole.fixedDarkBg') ||
                lines[i].contains('headerInk') && lines[i].contains('AppRole.fixedDarkText'));
        if (isAllowed) {
          reads++;
        } else {
          hits.add('${f.path}:${i + 1}  ${lines[i].trim()}');
        }
      }
    }
    expect(hits, isEmpty, reason: 'only underArt, carouselInk and headerInk may read the dark column:\n${hits.join('\n')}');
    expect(reads, 3, reason: 'each of the three reads is there once');
  });

  // Every hue role gets a colour no app colour has, in both looks; then nothing the boards draw may be one of them.
  for (final dark in [false, true]) {
    test('${dark ? 'dark' : 'light'}: no board colour is a hue role (gold, amber, orange, signal, status)', () {
      final base = panelColorsFixture();
      final sentinel = <String, String>{
        for (var i = 0; i < hueKeys.length; i++) hueKeys[i]: '#${(0x0A0B00 + i * 0x010203).toRadixString(16).padLeft(6, '0')}',
      };
      PanelColors.install({
        'version': 'sentinel-hues',
        'light': {...(base['light'] as Map<String, dynamic>), ...sentinel},
        'dark': {...(base['dark'] as Map<String, dynamic>), ...sentinel},
      });
      AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
      addTearDown(() => AppThemeMode.setForTest(null));

      final palette = PanelColors.of(dark ? Brightness.dark : Brightness.light);
      final sentinels = {for (final k in hueKeys) palette[k]: k};
      expect(sentinels.length, hueKeys.length, reason: 'the sentinel colours are all different');

      final drawn = <String, Color>{
        for (var i = 0; i < RankingColors.boardBackgrounds.length; i++) 'boardBackgrounds[$i]': RankingColors.boardBackgrounds[i],
        'boardBackgroundDefault': RankingColors.boardBackgroundDefault,
        for (var i = 0; i < RankingColors.oldBackgrounds.length; i++) 'oldBackgrounds[$i]': RankingColors.oldBackgrounds[i],
        'oldBackgroundDefault': RankingColors.oldBackgroundDefault,
        'underArt': RankingColors.underArt,
        'carouselInk': RankingColors.carouselInk,
        'homeCardCaptionPlate': RankingColors.homeCardCaptionPlate,
      };
      final hits = [
        for (final e in drawn.entries)
          if (sentinels.containsKey(e.value)) '${e.key} is the ${sentinels[e.value]} role',
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  }
}
