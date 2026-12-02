import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The words a screen reader says for an icon button are the same words the screen would show: a `semanticLabel` that is a strings
/// constant is translated (`.tr()`), not read out as the English key to a person whose phone is in Arabic.
void main() {
  test('no semanticLabel of the chat family is an English key read as it is', () {
    final raw = RegExp(r'semanticLabel:\s*\w+Strings\.\w+(?!\.tr\(\))(?=[,)\s])');
    final hits = <String>[];
    for (final d in ['chats', 'messages', 'groups', 'channels', 'chat_stories', 'customer_service']) {
      for (final f in Directory('lib/src/features/$d').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (raw.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(hits, isEmpty);
  });
}
