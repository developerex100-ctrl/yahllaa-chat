import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The chat ships without commentary: no comment in its files tells a history («was», «legacy», «Phase 8») or leaves work behind (TODO, FIXME, HACK),
/// and none names the old realtime provider. The only comments left are the one-line `ignore` directives and the short docs of the public ports and slots.
void main() {
  final banned = RegExp(r'\b(legacy|todo|fixme|hack|phase\s*\d*|centrifug\w*)\b', caseSensitive: false);
  const roots = ['lib/src/features/chats', 'lib/src/features/messages', 'lib/src/features/groups', 'lib/src/features/channels'];

  Iterable<File> files() => [
        for (final r in roots)
          for (final e in Directory(r).listSync(recursive: true))
            if (e is File && e.path.endsWith('.dart') && !e.path.endsWith('.g.dart')) e,
      ];

  test('no comment of a chat file carries a banned word', () {
    final hits = <String>[];
    for (final f in files()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final t = lines[i].trimLeft();
        if (t.startsWith('//') && banned.hasMatch(t)) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('a chat file holds no whole-line comment except an ignore directive or a doc line', () {
    final hits = <String>[];
    for (final f in files()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final t = lines[i].trimLeft();
        if (t.startsWith('//') && !t.startsWith('///') && !t.startsWith('// ignore')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });
}
