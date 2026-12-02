import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The moment feature draws with the kit: a gap, a padding, a corner and a text step are tokens (`AppSpace`, `AppRadius`, `AppText`), a page is
/// an `AppScaffold`, and no `TextStyle(` or font size is written by hand. The audit of 11-10 found these by the hundred; this keeps them out.
void main() {
  final forbidden = <String, RegExp>{
    'raw gap N.hBox / N.wBox': RegExp(r'(?<![\w.])\d+(?:\.\d+)?\.(?:h|w)Box\b'),
    'raw padding context.padding*(numbers)': RegExp(r'context\.padding(?:Symmetric|Only|All)\('),
    'raw corner N.radius': RegExp(r'(?<![\w.])\d+(?:\.\d+)?\.radius(?:Circular)?\b'),
    'hand-made TextStyle(': RegExp(r'(?<![\w.])TextStyle\('),
    'raw fontSize': RegExp(r'\bfontSize:'),
    'raw Scaffold(': RegExp(r'(?<![\w.])Scaffold\('),
  };

  test('no file under features/moment writes a size, a corner, a padding or a text style by hand', () {
    final hits = <String>[];
    for (final f in Directory('lib/src/features/moment').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final source = f.readAsStringSync();
      final lines = source.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        forbidden.forEach((name, re) {
          if (re.hasMatch(lines[i])) hits.add('${f.path}:${i + 1} [$name] ${lines[i].trim()}');
        });
      }
      // a theme style whose .size( sits on the next line
      for (final m in RegExp(r'context\.body(?:Small|Medium|Large)(?:\s*\.(?:w\d00|bold|colorExt\([^;]*?\)))*\s*\.size\(\d+\)').allMatches(source)) {
        final n = int.parse(RegExp(r'\.size\((\d+)\)').firstMatch(m.group(0)!)!.group(1)!);
        if (n < 20) hits.add('${f.path} [raw text size .size($n)] ${m.group(0)!.replaceAll(RegExp(r'\s+'), ' ')}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
