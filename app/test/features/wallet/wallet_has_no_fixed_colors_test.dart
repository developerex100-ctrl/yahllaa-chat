import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The wallet feature holds no colour of its own: every colour is an `AppRole`, computed from the panel's six colours.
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
    'hex literal': RegExp(r"0x[0-9A-Fa-f]{8}\b|'#[0-9A-Fa-f]{3,8}'"),
  };

  test('the scan knows the fixed colour names', () {
    expect(legacy, containsAll(['white', 'black', 'onDark', 'pink', 'grayMouce4']));
  });

  test('no file under features/wallet holds a fixed colour', () {
    final hits = <String>[];
    for (final f in Directory('lib/src/features/wallet').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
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

  // The warm roles (gold, amber, orange, the live signal) keep one hue whatever the buyer chose, so they are for what they MEAN (a coin
  // amount, a VIP mark), never for a header, a card or an icon. The wallet's coin is a picture; its amount reads the text roles.
  final warm = RegExp(r'\b(?:AppRole|ColorManager\.role)\.(?:gold|goldDeep|amber|amberDeep|orange|orangeDeep|signal)\b');

  Iterable<MapEntry<String, List<String>>> walletCode() sync* {
    for (final f in Directory('lib/src/features/wallet').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      yield MapEntry(f.path.replaceAll(r'\', '/'), [for (final l in f.readAsLinesSync()) if (!l.trimLeft().startsWith('//')) l]);
    }
  }

  test('no file under features/wallet paints with a warm hue role', () {
    final hits = <String>[];
    for (final f in walletCode()) {
      for (var i = 0; i < f.value.length; i++) {
        if (warm.hasMatch(f.value[i])) hits.add('${f.key}:${i + 1} ${f.value[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: 'a hue role is for a meaning; a header, a card or an icon reads AppRole.bar / surface / textSecondary\n${hits.join('\n')}');
  });

  // `success` and `danger` are the panel's FILLS (a disc, a badge); a text takes `successText` / `dangerText`, the roles that read on the
  // card in every identity. The fills do not: the green is 3.1:1 on a white card and the red 3.7:1 on the dark one (red identity), so an
  // amount painted with them fails the 4.5:1 a text needs. A fill is a `color:` argument of its own line (a decoration), and the ink laid over
  // a fill is the one that reads on it (`ColorManager.inkOn(fill)`); anything else is a text.
  final statusFill = RegExp(r'\bAppRole\.(?:success|danger)\b');
  final asDecorationFill = RegExp(r'^\s*color:\s*AppRole\.(?:success|danger),\s*$');
  final inkOverFill = RegExp(r'ColorManager\.inkOn\(AppRole\.(?:success|danger)\)');

  test('no text in features/wallet is painted with the success or danger fill', () {
    final hits = <String>[];
    for (final f in walletCode()) {
      for (var i = 0; i < f.value.length; i++) {
        final line = f.value[i];
        if (statusFill.hasMatch(line) && !asDecorationFill.hasMatch(line) && !inkOverFill.hasMatch(line)) hits.add('${f.key}:${i + 1} ${line.trim()}');
      }
    }
    expect(hits, isEmpty, reason: 'a text reads AppRole.successText / AppRole.dangerText\n${hits.join('\n')}');
  });

  // The dark column of the panel is the look of a media page: the wallet is a themed page and reads it nowhere.
  final darkColumn = RegExp(r'AppRole\.(?:fixedDark\w*|fixedAccent)|PanelColors\.of\(|fixedDark\s*:\s*true');

  test('the wallet reads the dark column of the panel nowhere', () {
    final hits = <String, int>{};
    for (final f in walletCode()) {
      final n = f.value.where(darkColumn.hasMatch).length;
      if (n > 0) hits[f.key] = n;
    }
    expect(hits, isEmpty, reason: '$hits');
  });
}
