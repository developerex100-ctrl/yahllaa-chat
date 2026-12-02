import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The moments know no room (owner 2026-11-06): no class, call, asset or text of this feature names a room, a seat or a gift-room image.
void main() {
  final word = RegExp(r'room|غرف|\bseats?\b|seatNumberFor|مقعد|مقاعد', caseSensitive: false);

  test('no file of the moments feature (code, strings, asset list) names a room or a seat', () {
    final hits = <String>[];
    for (final f in Directory('lib/src/features/moment').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') || f.path.endsWith('.yaml'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (word.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('the room-named asset files are gone', () {
    for (final p in ['gift_room.svga', 'seat.png']) {
      expect(File('lib/src/features/moment/assets/icons/$p').existsSync(), isFalse, reason: p);
    }
  });
}
