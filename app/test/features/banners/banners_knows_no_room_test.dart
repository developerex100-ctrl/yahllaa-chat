import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The banners know no room and no live broadcast (owner 2026-11-06): no placement inside a room, no banner that opens a room, no place named after a room.
void main() {
  test('no file of the banners feature names a room, a live broadcast, a pk or a seat', () {
    final pattern = RegExp(r'(?<![a-z])rooms?(?![a-z])|inRoom|in_room|isLocked|(?<![a-z])pk(?![a-z])|(?<![a-z])seats?(?![a-z])|(?<![a-z])live(?![a-z])|party', caseSensitive: false);
    final hits = <String>[];
    for (final file in Directory('lib/src/features/banners').listSync(recursive: true).whereType<File>()) {
      final path = file.path.replaceAll('\\', '/');
      if (!RegExp(r'\.(dart|yaml|json|md)$').hasMatch(path)) continue;
      final found = pattern.allMatches(file.readAsStringSync()).map((m) => m.group(0)!.toLowerCase()).toSet();
      if (found.isNotEmpty) hits.add('$path : ${found.join(', ')}');
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
