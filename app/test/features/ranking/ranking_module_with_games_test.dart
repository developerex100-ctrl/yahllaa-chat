// The games module no longer answers /rank_screen. Apart from ranking_module_registers_rank_screen_test.dart so that
// base + ranking alone keeps that one.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/games/games_module.dart';
import 'package:general/src/features/ranking/ranking_routes.dart';

void main() {
  test('GamesModule does not answer /rank_screen', () {
    expect(GamesModule().generateRoute(const RouteSettings(name: RankingRoutes.screen, arguments: 1)), isNull);
  });
}
