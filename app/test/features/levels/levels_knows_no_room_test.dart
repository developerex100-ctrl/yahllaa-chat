import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The levels feature knows no room (and no CP): the room level, its page, its route, its place and its texts belong to the room feature,
/// which brings them when it is installed. A word of those in this feature's files is a feature that cannot be installed alone.
void main() {
  final word = RegExp(r'room|غرف|\bcp\b|tiers_view', caseSensitive: false);

  test('no file of the levels feature (code, strings) names a room, a CP or the room level page', () {
    final hits = <String>[];
    for (final f in Directory('lib/src/features/levels').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') || f.path.endsWith('.yaml'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (word.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('the room level files are gone', () {
    for (final p in ['view/room_level_page.dart', 'data/room_level_model.dart', 'domain/room_level_entity.dart', 'domain/room_level_badges_uc.dart']) {
      expect(File('lib/src/features/levels/$p').existsSync(), isFalse, reason: p);
    }
  });
}
