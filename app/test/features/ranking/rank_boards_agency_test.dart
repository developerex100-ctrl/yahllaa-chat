// The one board test that needs the agency feature (its `agencyRankingTab`): apart from rank_boards_test.dart so that
// base + ranking alone keeps every other board test.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/agency/presentation/ranking/agency_ranking_tab.dart';
import 'package:general/src/features/ranking/presentation/rank_boards.dart';

List<String> ids() => resolveRankBoards().map((b) => b.id).toList();

void main() {
  tearDown(() {
    Places.clear();
    AppFeatures.reset();
  });

  test(
    'the real agency board shows when agency registered it, not without',
    () {
      expect(ids(), isNot(contains('agency')));
      Places.register('ranking.tab', agencyRankingTab);
      expect(ids(), contains('agency'));
      expect(
        resolveRankBoards().firstWhere((b) => b.id == 'agency').legacyIndex,
        4,
      );
      AppFeatures.applyFromJson({
        'agencies': {'enabled': false},
      });
      expect(ids(), isNot(contains('agency')));
    },
  );
}
