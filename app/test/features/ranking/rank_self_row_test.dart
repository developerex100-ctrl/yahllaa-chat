// The row the owner asked for, pinned to the foot of every board:
//
//     الخاص بي                  : 0 💎
//     للوصول للشخص الأعلى : 0 💎
//
// Two lines, and the only two-line row on the screen. Your own figure, because
// you are the one person entitled to it, and under it the distance to the row
// DIRECTLY above — not the climb to tenth place. "Pass #76" is tonight's work;
// "you are millions behind tenth" is a reason to close the app.
//
// Neither line is red and neither says anything about what is "left". It used
// to say "20K باقي لك" in alarm pink, which turns a target into a warning.
//
// Translations are not loaded under test, so easy_localization returns the key
// — which IS the English text in this app.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_self_row.dart';

void main() {
  /// The board's `user` card. `avatar` is deliberately empty so the row falls
  /// back to initials and the test never reaches for the network.
  UserTopEntity card(Map<String, dynamic> standing) => UserTopEntity(
        userId: 501,
        name: 'Layan',
        avatar: '',
        standing: RankStanding.fromJson(standing).copyWith(isMe: true),
      );

  Future<void> pump(WidgetTester tester, UserTopEntity? self) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Expanded(child: SizedBox.expand()),
                RankSelfRow(
                  self: self,
                  index: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const toAbove = 'To pass above : ';
  const mine = 'My total : ';

  testWidgets('#77 gets both lines: what they have and what the step costs',
      (tester) async {
    await pump(
      tester,
      card(const {
        'rank': 77,
        'score': 45000,
        'gap_to_above': 20000,
      }),
    );

    expect(find.text('77'), findsOneWidget);
    expect(find.text('Layan'), findsOneWidget);
    expect(find.text('You'), findsOneWidget,
        reason: 'the row has to read as mine, not as another list entry');

    expect(find.text(mine), findsOneWidget);
    expect(find.text('45,000'), findsOneWidget);
    expect(find.text(toAbove), findsOneWidget);
    expect(find.text('20,000'), findsOneWidget);
  });

  testWidgets('nothing on the row says anything is "left"', (tester) async {
    await pump(
      tester,
      card(const {'rank': 77, 'score': 45000, 'gap_to_above': 20000}),
    );

    expect(find.textContaining('left'), findsNothing);
    expect(find.textContaining('move up'), findsNothing);
  });

  testWidgets('the row sits on the bottom edge, not at the end of the list',
      (tester) async {
    await pump(
      tester,
      card(const {'rank': 77, 'score': 45000, 'gap_to_above': 20000}),
    );

    final row = tester.getRect(find.byType(RankSelfRow));
    expect(row.bottom, tester.getRect(find.byType(Scaffold)).bottom,
        reason: 'at #77 the answer must not be ten rows of scrolling away');
  });

  testWidgets('first place keeps its figure and is told it is first',
      (tester) async {
    await pump(
      tester,
      card(const {
        'rank': 1,
        'score': 900000,
        'gap_to_above': null,
      }),
    );

    expect(find.text('Top 1'), findsOneWidget);
    expect(find.text(toAbove), findsNothing,
        reason: 'nobody is above them, so there is nothing to chase');

    // Their own total is still theirs to see, even at the top.
    expect(find.text(mine), findsOneWidget);
    expect(find.text('900K'), findsOneWidget);
  });

  testWidgets('a tie prints the step it is, not a slogan', (tester) async {
    await pump(
      tester,
      card(const {'rank': 12, 'score': 45000, 'gap_to_above': 1}),
    );

    expect(find.text(toAbove), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('One step away'), findsNothing);
  });

  testWidgets('off the board says so instead of printing a zero step',
      (tester) async {
    await pump(
      tester,
      card(const {
        'rank': 0,
        'score': 0,
        'gap_to_above': null,
      }),
    );

    // The server sends a zero score and no distance for someone who has not
    // started. The figure is honest; a "0 to reach the person above" would not
    // be — it would read as "you are already level with them".
    expect(find.text(mine), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Not ranked yet'), findsOneWidget);
    expect(find.text(toAbove), findsNothing);
  });

  testWidgets('a board with no user card draws nothing', (tester) async {
    await pump(tester, const UserTopEntity());

    expect(find.text('You'), findsNothing);
    expect(find.byType(SizedBox), findsWidgets);
  });

  // A long name next to two long labels on a narrow phone, in Arabic. A
  // RenderFlex overflow here fails the test, which is the point: the labels are
  // the longest strings on the board and they ship in six languages.
  testWidgets('a long name in RTL on a narrow screen does not overflow',
      (tester) async {
    // A real narrow handset (360 x 640 logical), so ScreenUtil scales against
    // the same width the row is actually given.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 360,
                  child: RankSelfRow(
                    self: UserTopEntity(
                      userId: 501,
                      name: 'عبد الرحمن بن عبد الله الطويل جدا',
                      avatar: '',
                      standing: RankStanding.fromJson(const {
                        'rank': 12345,
                        'score': 987654321,
                        'gap_to_above': 123456789,
                      }).copyWith(isMe: true),
                    ),
                    index: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('123.5M'), findsOneWidget);
  });

  testWidgets('99,999 on both lines at 360 wide and text x1.3 is drawn whole: no overflow, no ellipsis', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: w!),
          home: Scaffold(
            body: Column(children: [
              const Expanded(child: SizedBox.expand()),
              RankSelfRow(self: card(const {'rank': 9, 'score': 99999, 'gap_to_above': 99999}), index: 1),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'overflow');
    expect(find.text('99,999'), findsNWidgets(2));
    for (final p in tester.renderObjectList<RenderParagraph>(find.text('99,999'))) {
      expect(p.didExceedMaxLines, isFalse, reason: 'ellipsis');
    }
  });
}
