import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The gift and lucky_gift features hold no colour of their own: every colour is an `AppRole`, computed from the panel's six colours.
/// A literal, a Material named colour, a `ColorManager`/`LegacyColors` fixed colour or a hex string brings the app back to a look the panel cannot change.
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
    'PinnedColors': RegExp(r'PinnedColors'),
    'hex literal': RegExp(r"0x[0-9A-Fa-f]{8}\b|'#[0-9A-Fa-f]{3,8}'"),
  };

  test('the scan knows the fixed colour names', () {
    expect(legacy, containsAll(['white', 'black', 'onDark', 'pink', 'grayMouce4']));
  });

  test('no file under features/gift or features/lucky_gift holds a fixed colour', () {
    final hits = <String>[];
    final files = [
      for (final d in ['lib/src/features/gift', 'lib/src/features/lucky_gift']) ...Directory(d).listSync(recursive: true).whereType<File>(),
    ];
    for (final f in files) {
      if (!f.path.endsWith('.dart')) continue;
      // the one allowance: the mico look's own FIXED palette (owner decision 2026-11-23), pinned below
      if (f.path.replaceAll('\\', '/').endsWith('features/gift/gift_mico_palette.dart')) continue;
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
}
