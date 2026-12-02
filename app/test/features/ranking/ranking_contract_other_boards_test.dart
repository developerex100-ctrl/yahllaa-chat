// The boards other features register in the rankings screen (families, agencies) read the same contract: no figure
// unless the reader may see one. Apart from ranking_contract_no_absolute_scores_test.dart so that base + ranking alone keeps that one.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/data/model/agency_ranking_model.dart';
import 'package:general/src/features/family/data/model/family_rank_model.dart';

void main() {
  group('other boards read the contract', () {
    test('families — `rank` is a position now, and only mine has a figure',
        () {
      final theirs = FamilyRankModel.fromJson(const {
        'id': 4,
        'name': 'Family',
        'introduce': '',
        'image': '',
        'rank': 6,
        'is_me': false,
        'country': null,
        'level': '',
      });
      final mine = FamilyRankModel.fromJson(const {
        'id': 5,
        'name': 'Mine',
        'introduce': '',
        'image': '',
        'rank': 7,
        'is_me': true,
        'score': 4000,
        'score_text': '4K',
        'gap_to_above': 250,
        'gap_to_above_text': '250',
        'country': null,
        'level': '',
      });

      expect(theirs.standing.rank, 6);
      expect(theirs.standing.scoreText, isNull,
          reason: '`rank` used to hold the coin total under a position name');
      expect(mine.standing.scoreText, '4,000');
      expect(mine.standing.gapText, '250');
    });

    test('agencies — no figure unless the reader runs the agency', () {
      final outsider = AgencyRankingModel.fromJson(const {
        'rank': 3,
        'id': 12,
        'name': 'Agency',
        'notice': '',
        'phone': '',
        'img': '',
        'gap_to_above': 2100000,
        'owner': <String, dynamic>{},
      });
      final owner = AgencyRankingModel.fromJson(const {
        'rank': 2,
        'id': 12,
        'name': 'Agency',
        'notice': '',
        'phone': '',
        'img': '',
        'exp': 2500000,
        'target': 120.0,
        'owner': <String, dynamic>{},
      });

      expect(outsider.standing.rank, 3);
      expect(outsider.standing.scoreText, isNull);
      expect(outsider.target, isNull);
      // The agency tab is one of the six boards, so it carries the step too.
      expect(outsider.standing.gapText, '2.1M');
      expect(owner.standing.scoreText, '2.5M');
      expect(owner.target, 120.0);
    });
  });
}
