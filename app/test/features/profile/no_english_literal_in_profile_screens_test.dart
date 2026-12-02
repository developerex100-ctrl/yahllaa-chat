// No English wording is typed into a widget of the profile or the "me" page: every text is a key (a constant of the feature's strings file)
// that goes through `.tr()`, so the language the user chose reaches it. Measured on 2026-10-30: 0 literals in lib/src/features/profile and
// lib/src/features/layout/presentation/menu; this keeps it at 0.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final widgetText = RegExp(r'''\b(?:Text|TextWidget|SelectableText)\(\s*(?:const\s+)?['"]([^'"$\n]*[A-Za-z]{3}[^'"$\n]*)['"]''');
  final namedText = RegExp(r'''\b(?:title|subTitle|subtitle|label|labelText|hintText|tooltip|semanticLabel)\s*:\s*(?:const\s+)?['"]([^'"$\n]*[A-Za-z]{3}[^'"$\n]*)['"]''');

  List<String> literals(String dir) {
    final found = <String>[];
    for (final file in Directory(dir).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final code = line.trimLeft();
        if (code.startsWith('//')) continue;
        if (line.contains('.tr(')) continue;
        if (widgetText.hasMatch(line) || namedText.hasMatch(line)) {
          found.add('${file.path}:${i + 1}: ${code.length > 90 ? code.substring(0, 90) : code}');
        }
      }
    }
    return found;
  }

  test('the profile feature types no English wording into a widget', () {
    expect(literals('lib/src/features/profile'), isEmpty);
  });

  test('the menu page types no English wording into a widget', () {
    expect(literals('lib/src/features/layout/presentation/menu'), isEmpty);
  });

  test('the guard sees a literal when there is one (mutation)', () {
    const sample = "child: Text('Hello there friend'),";
    expect(widgetText.hasMatch(sample), isTrue);
    expect(widgetText.hasMatch("child: Text(ProfileStrings.x.tr()),"), isFalse);
  });

  // a label a native screen may print (the crop sheet names its ratios by the `name` of a preset): numbers only, no wording
  final presetName = RegExp(r'''String get name\s*=>\s*['"]([^'"$\n]*[A-Za-z]{3}[^'"$\n]*)['"]''');

  test('a crop preset is named by its ratio, not by English wording', () {
    final found = <String>[];
    for (final file in Directory('lib/src/features/profile').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (presetName.hasMatch(lines[i])) found.add('${file.path}:${i + 1}');
      }
    }
    expect(found, isEmpty);
    expect(presetName.hasMatch("String get name => '2x3 (customized)';"), isTrue, reason: 'the guard sees the old label');
    expect(presetName.hasMatch("String get name => '2x3';"), isFalse);
  });
}
