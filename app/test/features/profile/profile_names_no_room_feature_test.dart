import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The profile holds no part of the rooms: the "live in a room" badge of a visited profile, its `now_room` field and the `from_room` flag
/// are the rooms feature's to add (through a slot) when it is installed; a profile without rooms must not carry them.
void main() {
  test('nothing in the profile folder reads now_room, enters a room or names the live badge', () {
    final root = Directory('lib/src/features/profile');
    expect(root.existsSync(), isTrue);
    final banned = RegExp(r"now_room|from_room|room\.enter|ProfileNowRoom|VisitorLiveBadge|visitedRoom|liveTrackBadge|comesFromRoom");
    final hits = <String>[];
    for (final f in root.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') || f.path.endsWith('.md'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  // Owner 2026-11-06: "there is nothing called rooms". Not a slot, a class, a field, a text or a comment of the profile names a room, a seat,
  // a mic or the PK; the rooms bring their own to the profile's generic places when they are installed again.
  test('no file of the profile folder names a room, a seat, a mic or the PK', () {
    final root = Directory('lib/src/features/profile');
    final banned = RegExp(r'room|غرف|(?<![A-Za-z])seats?(?![a-z])|(?<![A-Za-z])mic(?![a-z])|(?<![A-Za-z])PK(?![A-Za-z])', caseSensitive: false);
    final hits = <String>[];
    for (final f in root.listSync(recursive: true).whereType<File>().where((f) => RegExp(r'\.(dart|md|yaml|json)$').hasMatch(f.path))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
