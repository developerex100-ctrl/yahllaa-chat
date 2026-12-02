import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_standing_widget.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import '../../core/ui/identity_roles.dart';
import 'ranking_server_fake.dart';

/// The new skin's podium banners are fixed art (red, orange, blue), so what is written on them (the name and the standing) is the role that is
/// guaranteed over a picture, never `onDark` (nightblue's `onDark` is #7891BA, which is lost on those banners). On every identity, in both looks.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_podium_ink').path);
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

  forEveryIdentity('ranking podium ink', (tester, identity, look) async {
    for (final skin in ['new']) {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) => MaterialApp(home: const RankScreen(initialIndex: 0)),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(
        find.text('Layan'),
        findsWidgets,
        reason: '$skin: the podium is drawn',
      );
      final name = tester.widget<Text>(find.text('Layan').first);
      {
        expect(
          name.style?.color,
          RankingColors.headerInk,
          reason: 'new podium name',
        );
        final standing =
            tester
                .widgetList<RankStandingWidget>(find.byType(RankStandingWidget))
                .first;
        expect(
          standing.color,
          RankingColors.headerInk,
          reason: 'new podium standing',
        );
      }
    }
  });
}
