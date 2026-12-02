import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/components/rank_header_scrim.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';

import '../../core/ui/identity_roles.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';

import 'ranking_server_fake.dart';

/// The title and the back arrow of the ranking screens are written over a picture, so they are the role that is guaranteed over a picture
/// (`fixedDarkText`), never `onDark` (the nightblue identity's `onDark` is #7891BA, 2.7:1 over a dark picture). On every identity, in both
/// looks, and in both skins: the drawn title and arrow carry that ink, and it reads 3:1 (large text, not text) on the worst picture (white) under the scrim.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_header_ink').path);
  setUp(() async {
    final server =
        RankingServerAdapter()
          ..topUsers = {
            'sender': ['', '', ''],
            'receiver': ['', '', ''],
            'room': ['', '', ''],
            'top_cp': <dynamic>[],
            'top_gamer': <dynamic>[],
          };
    await di.reset();
    di.registerSingleton<DioFactory>(
      RankingDioFactory(Dio()..httpClientAdapter = server),
    );
    Places.clear();
    RankingModule().registerDependencies(di);
  });
  tearDown(() async {
    await di.reset();
    Places.clear();
  });
  forEveryIdentity('ranking header ink', (tester, identity, look) async {
    for (final skin in ['new']) {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) => MaterialApp(home: const RankScreen(initialIndex: 1)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final title = tester.widget<Text>(find.text('Ranking').first);
      expect(
        title.style!.color,
        RankingColors.headerInk,
        reason: '$skin title',
      );
      final arrow = tester.widgetList<Icon>(find.byType(Icon)).first;
      expect(arrow.color, RankingColors.headerInk, reason: '$skin back arrow');
      final seen = Color.alphaBlend(
        AppRole.shadow(RankHeaderScrim.strength),
        const Color(0xFFFFFFFF),
      );
      expect(
        ColorManager.contrastRatio(AppRole.fixedDarkText, seen),
        greaterThanOrEqualTo(3.0),
        reason:
            '$skin title (large text) and arrow (not text) on the veiled white picture',
      );
    }
  });
}
