import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The levels feature (and its charge addon) hold no colour of its own: every colour is an `AppRole`, computed from the panel's six colours.
/// A literal, a Material named colour, a `ColorManager`/`LegacyColors` fixed colour or a hex string brings the app back to a look the panel cannot change.
/// Nor does a level page hold a look of its own: it is never dark in both looks (`fixedDark`), its cards never wear a hue the six colours do not move
/// (the gold and its siblings, the old `LevelsColors`), so the cards are the accent and the pages follow the light and the dark look of the app.
void main() {
  final legacy = RegExp(r'Color (?:get )?(\w+) = LegacyColors\.')
      .allMatches(File('lib/src/core/ui/color_manager.dart').readAsStringSync())
      .map((m) => m.group(1)!)
      .toList();

  final forbidden = <String, RegExp>{
    'Color(0x literal': RegExp(r'\bColor\(\s*0x'),
    'Color.fromARGB/RGBO/from': RegExp(r'\bColor\.(?:fromARGB|fromRGBO|from)\('),
    'Material named colour': RegExp(r'\bColors\.(?!transparent\b)\w+'),
    'ColorManager fixed colour': RegExp(r'\bColorManager\.(?:' + legacy.join('|') + r')\b'),
    'LegacyColors': RegExp(r'\bLegacyColors\b'),
    'hex literal': RegExp(r"0x[0-9A-Fa-f]{8}\b|'#[0-9A-Fa-f]{3,8}'"),
    'fixedDark (a page that is dark in both looks, or its roles)': RegExp(r'\bfixedDark\w*'),
    'fixedAccent': RegExp(r'\bfixedAccent\b'),
    'goldDeep (a hue the six colours do not move)': RegExp(r'\bgoldDeep\b'),
    'a fixed-hue role (gold, amber, orange, signal)': RegExp(r'\bAppRole\.(?:gold|amber|amberDeep|orange|orangeDeep|signal)\b'),
    'LevelsColors': RegExp(r'\bLevelsColors\b'),
  };

  List<File> featureFiles() => ['levels', 'levels_charge']
      .expand((d) => Directory('lib/src/features/$d').listSync(recursive: true))
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the scan knows the fixed colour names', () {
    expect(legacy, containsAll(['white', 'black', 'onDark', 'pink', 'grayMouce4']));
  });

  test('no file under features/levels or levels_charge holds a fixed colour or a look of its own', () {
    final hits = <String>[];
    for (final f in featureFiles()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        forbidden.forEach((name, re) {
          if (re.hasMatch(lines[i])) hits.add('${f.path}:${i + 1} [$name] $line');
        });
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('the scan sees the shapes it forbids (it is not blind)', () {
    const bad = [
      'AppScaffold(fixedDark: true, body: x)',
      'color: AppRole.fixedDarkText',
      'LevelsColors.wealthCard',
      'AppRole.goldDeep',
      'AppRole.gold',
    ];
    for (final line in bad) {
      expect(forbidden.values.any((re) => re.hasMatch(line)), isTrue, reason: line);
    }
  });

  test('the old colour file of the feature is gone', () {
    expect(File('lib/src/features/levels/levels_colors.dart').existsSync(), isFalse);
  });
}
