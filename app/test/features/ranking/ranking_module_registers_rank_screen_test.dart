import 'package:general/src/features/ranking/ranking_routes.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/ranking/domain/use_cases/fetch_ranking_uc.dart';
import 'package:general/src/features/ranking/presentation/bloc/other_ranking/ranking_bloc.dart';
import 'package:general/src/features/ranking/ranking_looks.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:get_it/get_it.dart';

/// R-move: the ranking screens, their bloc and the `/rank_screen` route belong
/// to RankingModule. The button on the home header pushes `RankingRoutes.screen`
/// with an int index; that must arrive whether or not the games feature is
/// installed.
void main() {
  RouteSettings rank(Object? args) =>
      RouteSettings(name: RankingRoutes.screen, arguments: args);

  test('route name and the legacy int argument are unchanged', () {
    expect(RankingRoutes.screen, '/rank_screen');
  });

  test('RankingModule answers /rank_screen on its own', () {
    expect(RankingModule().generateRoute(rank(1)), isNotNull);
  });

  test('RankingModule alone registers what the screen needs', () {
    final di = GetIt.asNewInstance();
    RankingModule().registerDependencies(di);
    expect(di.isRegistered<RankingBloc>(), isTrue);
    expect(di.isRegistered<FetchRankingUC>(), isTrue);
  });

  testWidgets('the index the caller pushes reaches the screen (not always 0)', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    for (final index in [0, 1, 2, 5]) {
      final route =
          RankingModule().generateRoute(rank(index))!
              as MaterialPageRoute<dynamic>;
      final screen = route.builder(context);
      final passed = (screen as RankBoardLookBuilder).initialIndex;
      expect(passed, index);
    }
  });

  test('no import crosses between features/ranking and features/games', () {
    bool crosses(String dir, String other) =>
        !Directory(dir).existsSync()
            ? false
            : Directory(dir)
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('.dart'))
                .any((f) => f.readAsStringSync().contains('features/$other/'));
    expect(crosses('lib/src/features/ranking', 'games'), isFalse);
    expect(crosses('lib/src/features/games', 'ranking'), isFalse);
  });
}
