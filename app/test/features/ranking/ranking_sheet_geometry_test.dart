import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_podium.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_standing_widget.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';

/// The geometry of a board, measured where it is painted (spec 11-12, section 8):
///  - the sheet reaches the foot of the page, down to the reader's pinned row, whatever the number of rows (0, 1, 3, 30), and with 30 the
///    last row can be scrolled clear of that pinned row;
///  - on a full podium the second and third columns start under their frames' art and the frames start under the first place's column (4dp
///    at least), the avatar is the frame's hole (+2), and the standing line is written for the first place and for the reader only;
///  - the reader's row keeps the bottom inset of the phone (72 + 34 = 106) and its loading form is the same height; an empty board's sheet
///    begins 96 under the top of the page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_sheet_geometry').path);
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter();
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    RankingModule().registerDependencies(di);
  });
  tearDown(() async {
    await di.reset();
    Places.clear();
  });

  Map<String, dynamic> board({int others = 2, bool secondIsMe = false}) => {
    'user': rankingSelfCard(rank: 4 + others, score: 4200),
    'top': [rankingRow(1, 'Layan'), rankingRow(2, 'Dana', isMe: secondIsMe), rankingRow(3, 'Rami')],
    'other': [for (var i = 0; i < others; i++) rankingRow(4 + i, 'Player${4 + i}')],
    'others_pagination': null,
  };

  Future<void> open(WidgetTester tester, {double w = 390, double h = 844, double scale = 1, double inset = 0}) async {
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = FakeViewPadding(bottom: inset);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), viewPadding: EdgeInsets.only(bottom: inset)),
            child: child!,
          ),
          home: const RankScreen(initialIndex: 1),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  const sizes = [(360.0, 640.0), (390.0, 844.0)];
  // a tall page: the sheet's minimum is longer than a fixed height could be, so it can only be the page that sets it
  const tall = (390.0, 1400.0);

  for (final (w, h) in [...sizes, tall]) {
    for (final rows in [0, 1, 3, 30]) {
      testWidgets('${w.toInt()}x${h.toInt()}, $rows rows under the podium: the sheet reaches the pinned row, no text is cut under it', (tester) async {
        server.board = board(others: rows);
        await open(tester, w: w, h: h);
        final sheet = tester.getRect(find.byKey(const ValueKey('rank_sheet')).first);
        final pinned = tester.getRect(find.byKey(const ValueKey('rank_self_row')));
        expect(sheet.bottom, greaterThanOrEqualTo(pinned.top - 0.5), reason: 'the sheet never ends above the pinned row');
        if (rows <= 3 && h == tall.$2) {
          expect(sheet.bottom, closeTo(pinned.top, 1), reason: 'the sheet runs down to the pinned row, not to a fixed height');
        }
        if (rows == 30) {
          await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -6000));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.getRect(find.text('Player33')).bottom, lessThanOrEqualTo(pinned.top + 0.5), reason: 'the last row scrolls clear of the pinned row');
        }
        expect(tester.takeException(), isNull);
      });
    }

    for (final scale in [1.0, 1.3]) {
      testWidgets('${w.toInt()}x${h.toInt()} text x$scale, full podium: 2 and 3 sit under their art and under the first column, the avatar fills the hole, the standing is the first place\'s only', (tester) async {
        server.board = board();
        await open(tester, w: w, h: h, scale: scale);
        final first = tester.getRect(find.byKey(const ValueKey('rank_first_frame')));
        final second = tester.getRect(find.byKey(const ValueKey('rank_frame_2')));
        final third = tester.getRect(find.byKey(const ValueKey('rank_frame_3')));
        final layan = tester.getRect(find.text('Layan').first);
        final dana = tester.getRect(find.text('Dana').first);
        final rami = tester.getRect(find.text('Rami').first);

        expect(dana.top, greaterThanOrEqualTo(second.top + 0.9 * second.height - 0.5), reason: 'the second place\'s name is under its frame\'s art');
        expect(rami.top, greaterThanOrEqualTo(third.top + 0.9 * third.height - 0.5), reason: 'the third place\'s name is under its frame\'s art');
        expect(second.top, greaterThanOrEqualTo(layan.top + 62 + 4 - 0.5), reason: 'the second frame starts 4dp under the first place\'s column');
        expect(third.top, greaterThanOrEqualTo(layan.top + 62 + 4 - 0.5), reason: 'the third frame starts 4dp under the first place\'s column');
        expect(layan.top, greaterThanOrEqualTo(first.top + 0.885 * first.height - 0.5), reason: 'the first place\'s name is under its frame\'s art');

        for (final (key, frame) in [('rank_first_frame', first), ('rank_frame_2', second), ('rank_frame_3', third)]) {
          final avatar = tester.widget<UserImage>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(UserImage)));
          expect(avatar.imageSize, closeTo(0.288 * frame.height + 2, 0.01), reason: '$key: the avatar is the hole of the art, plus 2');
        }

        final podium = find.byType(RankPodium);
        expect(find.descendant(of: podium, matching: find.byType(RankStandingWidget)), findsOneWidget, reason: 'the standing line is the first place\'s alone');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the reader as the second place gets a standing line too: the first place\'s and theirs, nobody else\'s', (tester) async {
    server.board = board(secondIsMe: true);
    await open(tester);
    expect(find.descendant(of: find.byType(RankPodium), matching: find.byType(RankStandingWidget)), findsNWidgets(2));
  });

  testWidgets('the reader\'s row keeps the bottom inset of the phone: 72 + 34 = 106', (tester) async {
    server.board = board();
    await open(tester, inset: 34);
    expect(tester.getSize(find.byKey(const ValueKey('rank_self_row'))).height, closeTo(106, 0.5));
    expect(tester.getRect(find.byKey(const ValueKey('rank_self_row'))).bottom, closeTo(844, 0.5), reason: 'it stands on the bottom edge');
  });

  testWidgets('while the board loads the reader\'s row is the same height, so the page does not jump when the answer comes', (tester) async {
    final gate = Completer<void>();
    server.gate = gate;
    server.board = board();
    await open(tester, inset: 34);
    final loading = tester.getSize(find.byKey(const ValueKey('rank_self_skeleton'))).height;
    expect(loading, closeTo(106, 0.5), reason: 'the skeleton keeps the inset too');
    await tester.runAsync(() async {
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.getSize(find.byKey(const ValueKey('rank_self_row'))).height, closeTo(loading, 0.5));
  });

  testWidgets('a board nobody is on: the sheet begins 96 under the top of the page', (tester) async {
    server.full = false;
    await open(tester);
    final page = tester.getRect(find.byType(CustomScrollView).first);
    final sheet = tester.getRect(find.byKey(const ValueKey('rank_sheet')).first);
    expect(sheet.top - page.top, closeTo(96, 0.5));
  });

  testWidgets('the platform is 436.32 high on 390 wide when the reader is not on the podium', (tester) async {
    server.board = board();
    await open(tester);
    expect(tester.getSize(find.byType(RankPodium)).height, closeTo(436.32, 0.5));
  });

  for (final reader in [2, 3]) {
    testWidgets('the reader is the place $reader: the platform is 40 more (476.32), their whole standing is above the sheet, nothing above it moves', (tester) async {
      final b = board();
      (b['top'] as List)[reader - 1] = rankingRow(reader, reader == 2 ? 'Dana' : 'Rami', isMe: true);
      server.board = b;
      await open(tester);
      expect(tester.getSize(find.byType(RankPodium)).height, closeTo(476.32, 0.5), reason: '40 more, under their column');
      final sheet = tester.getRect(find.byKey(const ValueKey('rank_sheet')).first);
      final standings = find.descendant(of: find.byType(RankPodium), matching: find.byType(RankStandingWidget));
      expect(standings, findsNWidgets(2));
      for (final rect in [for (var i = 0; i < 2; i++) tester.getRect(standings.at(i))]) {
        expect(rect.bottom, lessThanOrEqualTo(sheet.top + 0.5), reason: 'the standing line is whole above the edge of the sheet');
      }
      final first = tester.getRect(find.byKey(const ValueKey('rank_first_frame')));
      expect(first.top, closeTo(tester.getRect(find.byType(RankPodium)).top + 8, 0.5), reason: 'nothing above the column of the reader moves');
    });
  }
}
