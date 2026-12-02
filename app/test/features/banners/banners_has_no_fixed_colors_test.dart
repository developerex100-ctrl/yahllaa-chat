import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A hard-coded colour in the banners feature: `Color(0x`, `Color.fromRGBO/fromARGB`, `LegacyColors`, `PinnedColors`,
/// `Colors.x` (but transparent) and a `#hex` literal.
final _fixed = RegExp(
    r'Color\(0x|Color\.from(RGBO|ARGB)|LegacyColors|PinnedColors|(^|[^A-Za-z])Colors\.(?!transparent)[a-z]|#[0-9A-Fa-f]{6}\b');

final _fixedNames = RegExp(
    r'ColorManager\.(white|black|grey|greyTextColor|grey2|greyDark|blue|divider|onDark|blackColor|orange|redAccount|black12|secondaryColor|lightYellow)\b');

Iterable<File> _sources() sync* {
  for (final f in Directory('lib/src/features/banners').listSync(recursive: true).whereType<File>()) {
    if (f.path.endsWith('.dart')) yield f;
  }
}

List<String> _scan(RegExp re) {
  final hits = <String>[];
  for (final f in _sources()) {
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trimLeft().startsWith('//')) continue;
      if (re.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
    }
  }
  return hits;
}

void main() {
  test('no file of the banners feature holds a fixed colour, they all come from the AppRole roles', () {
    expect(_scan(_fixed), isEmpty);
  });

  test('no file of the banners feature reads a fixed ColorManager colour', () {
    expect(_scan(_fixedNames), isEmpty);
  });

  test('the scan sees a fixed colour when one is written', () {
    expect(_fixed.hasMatch('color: Color(0xFF000000),'), isTrue);
    expect(_fixed.hasMatch('color: Colors.white,'), isTrue);
    expect(_fixed.hasMatch('color: Colors.transparent,'), isFalse);
    expect(_fixedNames.hasMatch('ColorManager.white'), isTrue);
  });
}
