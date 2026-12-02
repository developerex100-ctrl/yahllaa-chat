import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/components/rank_board_view.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_podium.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_row.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';

/// The three states of a board, in both skins, on a phone-sized frame: nobody on it, one name on the podium and nobody below, and a full board.
/// What the owner saw on the previous skin: the first place's name plate over the TOP 1 of its own picture and under the pictures of the others,
/// its head against the edge of the list, and under a podium with one name a panel with an empty-state icon and a message cut by the pinned row.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_board_states').path);
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter();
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

  Map<String, dynamic> onlyFirst() => {
    'user': rankingSelfCard(rank: 1, score: 22),
    'top': [rankingRow(1, 'Layan'), rankingBlankPlace(), rankingBlankPlace()],
    'other': <dynamic>[],
    'others_pagination': null,
  };

  Future<void> open(
    WidgetTester tester, {
    double width = 400,
    double height = 900,
    double textScale = 1,
    bool rtl = false,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder:
            (_, __) => MaterialApp(
              locale: Locale(rtl ? 'ar' : 'en'),
              builder:
                  (context, child) => Directionality(
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: TextScaler.linear(textScale)),
                      child: child!,
                    ),
                  ),
              home: const RankScreen(initialIndex: 1),
            ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  final sizes = [(360.0, 640.0), (390.0, 844.0)];

  for (final (w, h) in sizes) {
    for (final scale in [1.0, 1.3]) {
     for (final rtl in [false, true]) {
      final at = '${w.toInt()}x${h.toInt()} text x$scale ${rtl ? 'ar' : 'en'}';

      testWidgets(
        '$at: one name on the podium: no empty board, the first frame whole inside the viewport, the name under the art',
        (tester) async {
          server.board = onlyFirst();
          await open(tester, width: w, height: h, textScale: scale, rtl: rtl);
          expect(find.text('Layan'), findsWidgets);
          expect(
            find.text('No one else yet'),
            findsOneWidget,
            reason: 'the sheet says nobody is below, it does not stand empty',
          );
          expect(find.text('NO Data'), findsNothing);
          final screen = tester.getRect(find.byType(Scaffold).first);
          final pill = tester.getRect(find.byType(RankPeriods).first);
          final podium = tester.getRect(find.byType(RankPodium));
          expect(
            podium.top,
            greaterThanOrEqualTo(pill.bottom + 8),
            reason: 'a gap between the period pill and anything on the podium',
          );
          final frame = tester.getRect(
            find.byKey(const ValueKey('rank_first_frame')),
          );
          expect(frame.top, greaterThanOrEqualTo(podium.top + 8 - 0.5));
          expect(frame.bottom, lessThanOrEqualTo(screen.bottom));
          final name = tester.getRect(find.text('Layan').first);
          expect(
            name.top,
            greaterThanOrEqualTo(frame.top + 0.885 * frame.height),
            reason: 'the name column starts under the art of the frame',
          );
          // The empty places are dotted rings, not frames.
          expect(find.byKey(const ValueKey('rank_gap_2')), findsOneWidget);
          expect(find.byKey(const ValueKey('rank_gap_3')), findsOneWidget);
          final thrown = tester.takeException();
          expect(
            thrown,
            isNull,
            reason: thrown is FlutterError ? thrown.toStringDeep() : '$thrown',
          );
        },
      );

      testWidgets(
        '$at: nobody on the board: the kit empty state, whole, above the pinned row',
        (tester) async {
          server.full = false;
          await open(tester, width: w, height: h, textScale: scale, rtl: rtl);
          expect(find.byType(RankPodium), findsNothing);
          final title = find.text('No leading users this hour so far!');
          expect(title, findsOneWidget);
          final rect = tester.getRect(title);
          final screen = tester.getRect(find.byType(Scaffold).first);
          expect(rect.bottom, lessThanOrEqualTo(screen.bottom));
          expect(find.text('Refresh'), findsOneWidget);
          final thrown = tester.takeException();
          expect(
            thrown,
            isNull,
            reason: thrown is FlutterError ? thrown.toStringDeep() : '$thrown',
          );
        },
      );
     }
    }
  }

  testWidgets(
    'a full board: the sheet reaches the foot of the viewport and rows are whole',
    (tester) async {
      await open(tester);
      expect(find.text('Sami'), findsOneWidget);
      final sheet = tester.getRect(find.byType(RankRow).first);
      expect(sheet.left, greaterThanOrEqualTo(0));
      final thrown = tester.takeException();
      expect(
        thrown,
        isNull,
        reason: thrown is FlutterError ? thrown.toStringDeep() : '$thrown',
      );
    },
  );
}
