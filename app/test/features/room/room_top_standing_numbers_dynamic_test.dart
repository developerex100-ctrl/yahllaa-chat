import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_top_standing.dart';

/// The base's AppNum writes the figures of the room's top list (no private shortening): a small one is whole, a big one is short.
void main() {
  test('a small score and gap show whole with grouping, a big one is short', () {
    final small = RoomTopStanding.fromJson({'rank': 2, 'score': 1250, 'gap_to_above': 99999});
    expect(small.scoreText, '1,250');
    expect(small.gapText, '99,999');

    final big = RoomTopStanding.fromJson({'rank': 1, 'score': 250000, 'gap_to_above': 1250000});
    expect(big.scoreText, '250K');
    expect(big.gapText, '1.3M');
  });

  test('a score the server already wrote is kept, and no gap gives none', () {
    final s = RoomTopStanding.fromJson({'rank': 3, 'score_text': '7.5K', 'gap_to_above': 0});
    expect(s.scoreText, '7.5K');
    expect(s.gapText, isNull);
  });

  test('a decimal score is floored: 12345.7 shows 12,345, not 12,346; 1299999.9 stays 1.2M', () {
    expect(RoomTopStanding.fromJson({'rank': 2, 'score': 12345.7}).scoreText, '12,345');
    expect(RoomTopStanding.fromJson({'rank': 2, 'score': 1299999.9}).scoreText, '1.2M');
    expect(RoomTopStanding.fromJson({'rank': 2, 'score': 12345.7, 'gap_to_above': 12345.7}).gapText, '12,346');
  });

  test('the score is cut down and the gap rounds: the same 1,299,999 reads 1.2M as a score and 1.3M as a gap', () {
    final s = RoomTopStanding.fromJson({'rank': 1, 'score': 1299999, 'gap_to_above': 1299999});
    expect(s.scoreText, '1.2M', reason: 'a reached figure is never shown higher than it is');
    expect(s.gapText, '1.3M', reason: 'what is missing is never shown lower than it is');
  });
}
