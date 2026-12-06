import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/agency_standing.dart';

/// Owner 11-19: the agencies list writes a small figure in full with grouping and shortens a big one (AppNum.adaptive), for the
/// agency's figure and for how far the row above is ahead.
void main() {
  test('a figure the server sent as a number: in full below 100K, short from it', () {
    final small = AgencyStanding.fromJson({'rank': 2, 'score': 99999, 'gap_to_above': 1250});
    expect(small.scoreText, '99,999');
    expect(small.gapText, '1,250');

    final big = AgencyStanding.fromJson({'rank': 2, 'score': 1250000, 'gap_to_above': 100000});
    expect(big.scoreText, '1.2M', reason: 'the achieved figure is cut');
    expect(big.gapText, '100K');
  });

  test('the achieved score is cut, the gap is rounded (Salim 11-20, as rooms, CP, family and ranking)', () {
    final s = AgencyStanding.fromJson({'rank': 2, 'score': 1299999, 'gap_to_above': 1299999});
    expect(s.scoreText, '1.2M', reason: 'never more than the agency reached');
    expect(s.gapText, '1.3M');
    expect(AgencyStanding.fromJson({'rank': 2, 'score': 12345}).scoreText, '12,345');

    final a = AgencyStanding.absolute(rank: 2, score: 1299999, gap: 1299999);
    expect(a.scoreText, '1.2M');
    expect(a.gapText, '1.3M');

    // 10K..99,999: in full, so a tight or compact form there (12.3K) is caught (Emad's review)
    final mid = AgencyStanding.absolute(rank: 2, score: 12345, gap: 12345);
    expect(mid.scoreText, '12,345');
    expect(mid.gapText, '12,345');
  });

  test('server text is kept as it came when there is no number', () {
    expect(AgencyStanding.fromJson({'rank': 3, 'score_text': '12K'}).scoreText, '12K');
  });

  test('absolute figures follow the same rule', () {
    final s = AgencyStanding.absolute(rank: 1, score: 4500, gap: 9000000000000000);
    expect(s.scoreText, '4,500');
    expect(s.gapText, '9Q');
  });
}
