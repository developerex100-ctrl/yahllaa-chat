import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/features/games/ranking_entry.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

/// R-move-2: every non-header button/card that pushes `RankingRoutes.screen`
/// disappears when the ranking feature is not installed or is closed.
void main() {
  tearDown(() {
    homeActions.clear();
    AppFeatures.reset();
  });

  test('not installed => entry points hidden', () {
    expect(rankingEntryVisible, isFalse);
  });

  test('installed and open => visible', () {
    homeActions.register(rankingHomeAction);
    expect(rankingEntryVisible, isTrue);
  });

  test('installed but closed by the server => hidden', () {
    homeActions.register(rankingHomeAction);
    AppFeatures.applyFromJson({
      'ranking': {'enabled': false},
    });
    expect(rankingEntryVisible, isFalse);
  });

  test('every screen that pushes the ranking route is guarded', () {
    const guarded = {
      'lib/src/features/games/presentation/games/view/components/games_tab_view_body.dart':
          'rankingEntryVisible',
    };
    guarded.forEach((path, token) {
      expect(File(path).readAsStringSync().contains(token), isTrue,
          reason: path);
    });
  });
}
