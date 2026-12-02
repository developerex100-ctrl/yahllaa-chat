import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A comment in the profile explains a reason the code does not show, and nothing else: no history (legacy, used to, until a date, moved
/// from), no ticket or person, no TODO, no code that was commented out.
final RegExp _story = RegExp(
  r'\blegacy\b|\bTODO\b|\bFIXME\b|\bHACK\b|\bused to\b|\bno longer\b|\bnot any more\b|\buntil 20\d\d|\bmoved (verbatim|as it was)\b|\brelocated\b|\bretired\b|\b(PF|CR|UD)-\d+\b|#\d{2,4}\b|\b(menna|john|hana|hosny|karam|ammar)\b',
  caseSensitive: false,
);
final RegExp _code = RegExp(r'^(return\b|final\b|var\b|await\b|on<\w+>\(|[\w.]+\(.*\);\s*$|[\w.]+\s*=\s*[^=].*;\s*$|\}\s*$|\{\s*$)');

List<String> _comments(Directory root) {
  final out = <String>[];
  for (final entity in root.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final match = RegExp(r'^\s*///?\s?(.*)$').firstMatch(lines[i]);
      if (match != null) out.add('${entity.path.replaceAll('\\', '/')}:${i + 1}:${match.group(1)}');
    }
  }
  return out;
}

String _text(String comment) => comment.substring(comment.indexOf(':', comment.indexOf('.dart:') + 6) + 1);

void main() {
  test('no comment of the profile tells history, names a ticket or a person, or holds code', () {
    final comments = _comments(Directory('lib/src/features/profile'));
    expect(comments.length, greaterThan(300), reason: 'the comments were read');

    final found = comments.where((c) {
      final text = _text(c);
      if (c.contains('///')) return _story.hasMatch(text);
      return _story.hasMatch(text) || _code.hasMatch(text.trim());
    }).toList();

    expect(found, isEmpty, reason: 'these comments tell a story or hold code');
  });

  test('the guard sees a story and dead code (mutation)', () {
    expect(_story.hasMatch('the legacy path'), isTrue);
    expect(_story.hasMatch('this used to wipe the filter'), isTrue);
    expect(_story.hasMatch('the order matters: read before write'), isFalse);
    expect(_code.hasMatch('final x = 1;'), isTrue);
    expect(_code.hasMatch('foo(bar);'), isTrue);
    expect(_code.hasMatch('the row is read first'), isFalse);
  });
}
