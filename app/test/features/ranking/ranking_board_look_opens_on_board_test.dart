import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/animated_asset_renderers.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/rank_boards.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_routes.dart';

import 'ranking_server_fake.dart';
import '../../support/settle_cache_spaces.dart';

/// The board the caller asks for (charm, index 2) reaches the screen of either look through the route's builder: the screen holds 2 and its
/// tab bar opens on the charm board, not on the first one.
void main() {
  late RankingServerAdapter server;
  late Directory hive;

  setUpAll(() async {
    hive = Directory.systemTemp.createTempSync('ranking_opens_on_board');
    Hive.init(hive.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await settleCacheSpaces();
    await Hive.close();
    try {
      hive.deleteSync(recursive: true);
    } on FileSystemException {
      // the OS cleans its temp folder
    }
  });

  setUp(() async {
    server = RankingServerAdapter()..topUsers = {'sender': ['', '', ''], 'receiver': ['', '', ''], 'room': ['', '', ''], 'top_cp': <dynamic>[], 'top_gamer': <dynamic>[]};
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    lookRegistry.clear();
    Look.reset();
    animatedAssetRenderers.clear();
    RankingModule().registerDependencies(di);
  });

  tearDown(() async {
    Look.reset();
    lookRegistry.clear();
    await di.reset();
    Places.clear();
  });

  for (final (look, expected) in [('classic', OldRankScreen), ('unified', RankScreen)]) {
    testWidgets('$look: the route opens the screen on the charm board (index 2)', (tester) async {
      Look.apply(look == 'classic' ? const <String, String>{} : <String, String>{'ranking.board': look});
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final route = RankingModule().generateRoute(const RouteSettings(name: RankingRoutes.screen, arguments: 2))! as MaterialPageRoute<dynamic>;
      await tester.pumpWidget(ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => MaterialApp(home: Builder(builder: route.builder))));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final screen = tester.widget(find.byWidgetPredicate((w) => w.runtimeType == expected));
      expect((screen as dynamic).initialIndex, 2, reason: '$look screen was handed the board the caller asked for');
      final charmAt = resolveRankBoards(withShared: look == 'unified').indexWhere((b) => b.legacyIndex == 2);
      expect(charmAt, greaterThan(0), reason: 'charm is not the first board, so a screen opened on 0 would be wrong');
      expect(tester.widget<TabBar>(find.byType(TabBar).first).controller!.index, charmAt);
    });
  }
}
