// What the trailing slot of a leaderboard row says, in the owner's words:
//
//     للوصول للشخص الأعلى : 4.5M 💎
//
// A label, a colon, a shortened figure and the board's unit mark — on EVERY
// row, not just the reader's. It used to be two lines of alarm-pink saying
// "20K باقي لك", drawn for exactly one row out of ten, because the server only
// computed the distance for the person asking. A board that answers "what does
// it take to move up" for one row answers nothing.
//
// Rank 1 says "Top 1": nobody is above them, so there is no distance, and
// their total is not published either.
//
// The reader's own row is the one row with two lines — their own figure, and
// under it the distance. They are the only person entitled to their own
// number, and the number is what gives the distance a size.
//
// Translations are not loaded under test, so easy_localization returns the key
// — which IS the English text in this app.
import 'package:general/src/features/ranking/presentation/widgets/rank_standing_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    RankStanding standing, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Center(
                child: RankStandingWidget(
                  standing: standing,
                  color: ColorManager.white,
                  unitIcon: const Icon(Icons.circle, key: Key('unit')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const toAbove = 'To pass above : ';
  const mine = 'My total : ';

  final anyText = find.byType(Text);
  final unit = find.byKey(const Key('unit'));

  testWidgets('a stranger row carries the step to the row above',
      (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {'rank': 4, 'gap_to_above': 4500000}),
    );

    expect(find.text(toAbove), findsOneWidget);
    expect(find.text('4.5M'), findsOneWidget);
    expect(unit, findsOneWidget,
        reason: 'the figure is read in the currency of its own board');

    // One line, and no absolute total: the distance is a difference, the total
    // is somebody else's business.
    expect(find.text(mine), findsNothing);
  });

  testWidgets('nothing red, nothing about what is "left"', (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {'rank': 9, 'gap_to_above': 20000}),
    );

    for (final text in tester.widgetList<Text>(anyText)) {
      expect(
        text.style?.color,
        ColorManager.white,
        reason: 'the step is a target, not an alarm — it takes the row colour',
      );
    }

    expect(find.textContaining('left'), findsNothing);
    expect(find.textContaining('move up'), findsNothing);
  });

  testWidgets('first place is told so, and publishes no total',
      (tester) async {
    // The server omits the score key entirely for a row the reader may not see
    // a figure for - absent, not zero - so a stranger at the top arrives here
    // with a rank and nothing else.
    await pump(
      tester,
      RankStanding.fromJson(const {'rank': 1, 'gap_to_above': null}),
    );

    expect(find.text('Top 1'), findsOneWidget);
    expect(find.text(toAbove), findsNothing,
        reason: 'nobody is above the leader, so there is no step');
    expect(find.text('100K'), findsNothing,
        reason: 'a stranger leader still does not publish their total');
  });

  testWidgets('my own row is the one row with two lines', (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {
        'rank': 2,
        'is_me': true,
        'score': 80000,
        'gap_to_above': 20001,
      }),
    );

    expect(find.text(mine), findsOneWidget);
    expect(find.text('80,000'), findsOneWidget);
    expect(find.text(toAbove), findsOneWidget);
    expect(find.text('20,001'), findsOneWidget);
  });

  testWidgets('the reader at the top keeps their figure and loses the step',
      (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {
        'rank': 1,
        'is_me': true,
        'score': 100000,
        'gap_to_above': null,
      }),
    );

    expect(find.text(mine), findsOneWidget);
    expect(find.text('100K'), findsOneWidget);
    expect(find.text('Top 1'), findsOneWidget);
  });

  testWidgets('a host seen by their agency owner keeps their real number',
      (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {
        'rank': 6,
        'is_me': false,
        'score': 12345,
        'gap_to_above': 800,
      }),
    );

    // The owner's explicit exception: an agency owner reads their own hosts'
    // actual figures. Unlabelled — "My total" in front of somebody else's
    // earnings would be a lie about whose they are.
    expect(find.text('12,345'), findsOneWidget);
    expect(find.text(mine), findsNothing);

    expect(find.text(toAbove), findsOneWidget);
    expect(find.text('800'), findsOneWidget);
  });

  testWidgets('a tie is one step, printed as the figure it is', (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {'rank': 3, 'gap_to_above': 1}),
    );

    expect(find.text(toAbove), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('off the board, the reader is told so', (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {'rank': null}).copyWith(isMe: true),
    );

    expect(find.text('Not ranked yet'), findsOneWidget);
    expect(find.text(toAbove), findsNothing,
        reason: 'no row above means no step, and a printed 0 would claim one');
  });

  testWidgets('a row with nothing to say draws nothing at all', (tester) async {
    await pump(tester, RankStanding.fromJson(const {'rank': 4}));

    expect(anyText, findsNothing);
    expect(unit, findsNothing,
        reason: 'a unit icon with no number is decoration on an empty slot');
  });

  testWidgets('rank 0 is a placeholder, not first place', (tester) async {
    await pump(tester, RankStanding.fromJson(const {'user_id': 0, 'rank': 0}));

    expect(find.text('Top 1'), findsNothing);
    expect(anyText, findsNothing);
  });

  // The label is a separate widget from the figure, so the Row — not the bidi
  // algorithm — decides where a Latin "4.5M" sits inside an Arabic sentence.
  testWidgets('in RTL the label leads and the figure follows it',
      (tester) async {
    await pump(
      tester,
      RankStanding.fromJson(const {'rank': 7, 'gap_to_above': 4500000}),
      direction: TextDirection.rtl,
    );

    expect(tester.takeException(), isNull);

    final label = tester.getRect(find.text(toAbove));
    final figure = tester.getRect(find.text('4.5M'));

    expect(figure.left, lessThan(label.left),
        reason: 'right to left: the label sits to the right of its figure');
  });
}
