import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// App wave5e #335 (edge 29): the room's rank sheet imported the family's
/// rank entity for a family branch no caller ever took (every top-three item
/// was built with `isFamily: false`; the room's copy of the leaderboard card
/// was referenced nowhere - the agency board has its own). The families board
/// is the family's own tab on the rankings screen (a RankingTab), so the room
/// names no family.
void main() {
  test('nothing under the room header names the family', () {
    final dir = Directory('lib/src/features/room/presentation/component/room_header');
    final named = <String>[
      for (final f in dir.listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && f.readAsStringSync().toLowerCase().contains('family')) f.path,
    ];
    expect(named, isEmpty);
  });

  test('the rank sheet still opens a user profile from the top three', () {
    final s = File('lib/src/features/room/presentation/component/room_header/rank_room/view/components/item_rank_top_three.dart')
        .readAsStringSync();
    expect(s.contains('userProfileNavigator'), isTrue);
    expect(s.contains('isFamily'), isFalse);
  });

  test('no caller still passes isFamily to the top three', () {
    final dir = Directory('lib/src/features/room');
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      expect(f.readAsStringSync().contains('rankFamilyEntity'), isFalse, reason: f.path);
    }
  });
}
