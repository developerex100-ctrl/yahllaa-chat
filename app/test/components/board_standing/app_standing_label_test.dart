// What the standing label does with the room it is given, in English and in Arabic, on the narrowest slot that can hold what it says.
//
// A row is `label : figure unit`. The figure and its unit mark are measured first and keep what they measure; the label takes the rest of
// the slot, and the dots are what is left of the label when even that is not enough. It used to be two Flexibles with the same flex, so the
// label was handed half of the room however little the figure needed of its half: "To pass abo..." in a slot that had room to spare.
//
// A podium card is a narrow column (a hundred points on a 400 handset: the sentence alone is 66 in English), so there the label and the
// figure do not share a line: the label on top with no colon (nothing follows it on its line), the figure and its mark under it, both
// centred. A centred slot that has no width to keep (a pill as wide as what is in it) keeps one line.
//
// The slots are measured, not typed: the test lays the label out in a wide slot, reads how wide each part wants to be, and then builds the
// slot that is exactly as wide as the parts are, so it holds in whatever font the machine has (the Arabic here is the fallback the engine
// finds, not the one on a phone). The Latin text is the app's own NotoSans, for the numbers of the real boards.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/board_standing/app_standing_label.dart';
import 'package:general/src/components/board_standing/board_standing_strings.dart';
import 'package:general/src/features/agency/agency_standing.dart';
import 'package:general/src/features/family/family_standing.dart';
import 'package:general/src/features/room/room_top_standing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _slot = Key('slot');
const _unit = Key('unit');
const _unitSize = 20.0;
const _gap = 4.0; // the space the label puts between a figure and its unit mark
const _white = Color(0xFFFFFFFF);
const _ink = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);

class _Words extends AssetLoader {
  const _Words(this.words);
  final Map<String, dynamic> words;

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async => words;
}

/// A language the label is read in. English loads no words at all: the key of a text is its English source.
class _Lang {
  const _Lang(this.name, [this.words]);

  final String name;
  final Map<String, dynamic>? words;

  bool get arabic => words != null;
  String get toAbove => (words?[BoardStandingStrings.standingToReachAbove] ?? BoardStandingStrings.standingToReachAbove) as String;
  String get mine => (words?[BoardStandingStrings.standingMyTotal] ?? BoardStandingStrings.standingMyTotal) as String;

  Future<void> open(WidgetTester tester, Widget slot) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final locale = Locale(arabic ? 'ar' : 'en');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      EasyLocalization(
        key: UniqueKey(),
        supportedLocales: [locale],
        path: 'unused',
        fallbackLocale: locale,
        saveLocale: false,
        assetLoader: _Words(words ?? const {}),
        startLocale: locale,
        child: Builder(
          builder: (context) => ScreenUtilInit(
            designSize: const Size(375, 812),
            builder: (_, __) => MaterialApp(
              debugShowCheckedModeBanner: false,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              home: Scaffold(body: slot),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

// Two Arabic wordings of "To pass above": the one the base ships and the one the table of terms moved it to.
final _languages = <_Lang>[
  const _Lang('English'),
  const _Lang('Arabic (the base wording)', {
    BoardStandingStrings.standingToReachAbove: 'للوصول للشخص الأعلى',
    BoardStandingStrings.standingMyTotal: 'الخاص بي',
    BoardStandingStrings.standingTopOne: 'أعلى 1',
    BoardStandingStrings.standingNotPlacedYet: 'لم تدخل الترتيب بعد',
  }),
  const _Lang('Arabic (the table of terms)', {
    BoardStandingStrings.standingToReachAbove: 'للتفوق على من فوقك',
    BoardStandingStrings.standingMyTotal: 'الخاص بي',
    BoardStandingStrings.standingTopOne: 'أعلى 1',
    BoardStandingStrings.standingNotPlacedYet: 'لم يتم ترتيبك بعد',
  }),
];

Widget _unitMark() => const SizedBox(key: _unit, width: _unitSize, height: _unitSize);

AppStandingLabel _label({int? position, bool isMe = false, String? score, String? gap, bool centered = false}) => AppStandingLabel(
      position: position,
      isMe: isMe,
      scoreText: score,
      gapText: gap,
      centered: centered,
      color: _white,
      textStyle: _ink,
      unitIcon: _unitMark(),
    );

Widget _unbounded(Widget child) => OverflowBox(alignment: Alignment.topLeft, minWidth: 0, maxWidth: double.infinity, child: child);

/// The slot of a list row: a share of the row, the label aligned to its end (`Expanded` + `Align`, as every board lays it out).
Widget _inRow(double width, Widget label) => _unbounded(
      SizedBox(key: _slot, width: width, child: Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: label)),
    );

/// The slot of a podium card: a column of a fixed width that centres what is in it.
Widget _onPodium(double width, Widget label) => _unbounded(
      SizedBox(
        key: _slot,
        width: width,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [label]),
      ),
    );

/// A podium slot that hands the label its width tight (the family card's `SizedBox(width: ...)` around the label).
Widget _onTightPodium(double width, Widget label) => _unbounded(SizedBox(key: _slot, width: width, child: label));

/// A pill that is as wide as what is in it: a Column in a Row, so the label is given no width to keep.
Widget _inPill(Widget label) => _unbounded(
      Row(mainAxisSize: MainAxisSize.min, children: [Column(mainAxisSize: MainAxisSize.min, children: [label])]),
    );

RenderParagraph _paragraph(WidgetTester tester, String text) {
  final finder = find.text(text);
  expect(finder, findsOneWidget, reason: 'the label draws "$text"');
  return tester.renderObject<RenderParagraph>(finder);
}

/// How wide the text wants to be on one line, whatever room it was given.
double _wants(WidgetTester tester, String text) => _paragraph(tester, text).getMaxIntrinsicWidth(double.infinity);

/// The width of the text as drawn.
double _drawn(WidgetTester tester, String text) => tester.getSize(find.text(text)).width;

bool _hasDots(WidgetTester tester, String text) => _paragraph(tester, text).didExceedMaxLines;

Rect _rect(WidgetTester tester, String text) => tester.getRect(find.text(text));

/// [a] comes before [b] on a line, in the direction the language reads.
bool _leads(Rect a, Rect b, {required bool arabic}) => arabic ? a.left >= b.right - 0.01 : a.right <= b.left + 0.01;

void _whole(WidgetTester tester, String text) {
  expect(_hasDots(tester, text), isFalse, reason: '"$text" is cut: it wants ${_wants(tester, text)}, it is drawn ${_drawn(tester, text)}');
  expect(_drawn(tester, text), closeTo(_wants(tester, text), 0.01));
}

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    loader.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await _font('AppFont', [for (final w in ['Regular', 'Medium', 'Bold']) 'assets/fonts/app/NotoSans-$w.ttf']);
  });

  for (final lang in _languages) {
    group(lang.name, () {
      testWidgets('the label leads the figure in the screen direction, and the figure is its own LTR isolate', (tester) async {
        await lang.open(tester, _inRow(400, _label(position: 4, gap: '16K')));
        final label = _rect(tester, '${lang.toAbove} : ');
        final figure = _rect(tester, '16K');
        expect(_leads(label, figure, arabic: lang.arabic), isTrue, reason: 'label $label must come before the figure $figure');
        final dir = Directionality.of(tester.element(find.text('16K')));
        expect(dir, ui.TextDirection.ltr, reason: 'the figure is isolated from the Arabic around it');
      });

      final toAbove = '${lang.toAbove} : ';
      final mine = '${lang.mine} : ';

      group('a row of a list: the figure is measured first, the label takes the rest', () {
        // The slot that is exactly as wide as the line `label : figure unit` is: the label's own width, the figure's, the gap, the unit mark.
        Future<double> narrowest(WidgetTester tester, Widget Function(double) slot, List<(String, String)> lines) async {
          await lang.open(tester, slot(600));
          return [for (final (label, figure) in lines) _wants(tester, label) + _wants(tester, figure) + _gap + _unitSize].reduce((a, b) => a > b ? a : b);
        }

        for (final figure in ['4.5M', '999.9Q']) {
          testWidgets('the whole line is shown on the narrowest slot that holds it ($figure)', (tester) async {
            Widget slot(double w) => _inRow(w, _label(position: 4, gap: figure));
            final fit = await narrowest(tester, slot, [(toAbove, figure)]);
            await lang.open(tester, slot(fit + 0.5));

            expect(tester.takeException(), isNull);
            _whole(tester, toAbove);
            _whole(tester, figure);

            // The label leads, the figure follows it, the unit mark closes the line; all of it inside the slot.
            final label = _rect(tester, toAbove);
            final value = _rect(tester, figure);
            final mark = tester.getRect(find.byKey(_unit));
            final box = tester.getRect(find.byKey(_slot));
            expect(_leads(label, value, arabic: lang.arabic), isTrue, reason: 'the label sits before its figure');
            expect(_leads(value, mark, arabic: lang.arabic), isTrue, reason: 'the unit mark sits after its figure');
            expect(label.left, greaterThanOrEqualTo(box.left - 0.01));
            expect(label.right, lessThanOrEqualTo(box.right + 0.01));
            expect(mark.left, greaterThanOrEqualTo(box.left - 0.01));
            expect(mark.right, lessThanOrEqualTo(box.right + 0.01));
          });
        }

        testWidgets('your own row: both of its lines are whole on the narrowest slot that holds the longer one', (tester) async {
          Widget slot(double w) => _inRow(w, _label(position: 5, isMe: true, score: '80K', gap: '20K'));
          final fit = await narrowest(tester, slot, [(mine, '80K'), (toAbove, '20K')]);
          await lang.open(tester, slot(fit + 0.5));

          expect(tester.takeException(), isNull);
          for (final text in [mine, '80K', toAbove, '20K']) {
            _whole(tester, text);
          }
          expect(_rect(tester, mine).top, lessThan(_rect(tester, toAbove).top), reason: 'your figure is the line above the step');
        });

        testWidgets('a roomy slot does not pull the label away from its figure', (tester) async {
          Widget slot(double w) => _inRow(w, _label(position: 4, gap: '4.5M'));
          final fit = await narrowest(tester, slot, [(toAbove, '4.5M')]);
          await lang.open(tester, slot(fit + 60));

          final label = _rect(tester, toAbove);
          final value = _rect(tester, '4.5M');
          final mark = tester.getRect(find.byKey(_unit));
          final box = tester.getRect(find.byKey(_slot));
          final gap = lang.arabic ? label.left - value.right : value.left - label.right;
          expect(gap, closeTo(0, 0.5), reason: 'the label ends where its figure begins');
          // The line sits at the end of the slot (the right in English, the left in Arabic).
          expect(lang.arabic ? mark.left : mark.right, closeTo(lang.arabic ? box.left : box.right, 0.5));
        });

        testWidgets('a slot a few points short: the label is the one that gets the dots, the figure and its mark stay whole', (tester) async {
          Widget slot(double w) => _inRow(w, _label(position: 4, gap: '4.5M'));
          final fit = await narrowest(tester, slot, [(toAbove, '4.5M')]);
          await lang.open(tester, slot(fit - 8));

          expect(tester.takeException(), isNull);
          expect(_hasDots(tester, toAbove), isTrue, reason: 'the label is what gives way');
          _whole(tester, '4.5M');
          final mark = tester.getRect(find.byKey(_unit));
          final box = tester.getRect(find.byKey(_slot));
          expect(mark.left, greaterThanOrEqualTo(box.left - 0.01));
          expect(mark.right, lessThanOrEqualTo(box.right + 0.01));
        });

        testWidgets('a slot too narrow for the figure and its mark: the figure gets the dots, nothing overflows', (tester) async {
          Widget slot(double w) => _inRow(w, _label(position: 4, gap: '999.9Q'));
          await lang.open(tester, slot(600));
          final group = _wants(tester, '999.9Q') + _gap + _unitSize;
          await lang.open(tester, slot(group - 10));

          expect(tester.takeException(), isNull, reason: 'an ellipsis is the honest outcome, an overflow stripe is not');
          expect(_hasDots(tester, '999.9Q'), isTrue);
          final mark = tester.getRect(find.byKey(_unit));
          final box = tester.getRect(find.byKey(_slot));
          expect(mark.left, greaterThanOrEqualTo(box.left - 0.01));
          expect(mark.right, lessThanOrEqualTo(box.right + 0.01));
        });
      });

      group('a podium card: the label over the figure, both centred', () {
        // The narrowest podium slot: as wide as the label alone, or as the figure and its mark, whichever wants more.
        Future<double> narrowest(WidgetTester tester, Widget Function(double) slot, List<(String, String)> lines) async {
          await lang.open(tester, slot(600));
          return [
            for (final (label, figure) in lines) ...[_wants(tester, label), _wants(tester, figure) + _gap + _unitSize],
          ].reduce((a, b) => a > b ? a : b);
        }

        for (final (name, place) in <(String, Widget Function(double, Widget))>[('in a column', _onPodium), ('in a tight box', _onTightPodium)]) {
          for (final figure in ['1.2K', '999.9Q']) {
            testWidgets('$name: the label has no colon and is whole, the figure and its mark are on the line under it ($figure)', (tester) async {
              Widget slot(double w) => place(w, _label(position: 3, gap: figure, centered: true));
              final fit = await narrowest(tester, slot, [(lang.toAbove, figure)]);
              await lang.open(tester, slot(fit + 0.5));

              expect(tester.takeException(), isNull);
              expect(find.text(toAbove), findsNothing, reason: 'nothing follows the label on its line, so it has no colon');
              _whole(tester, lang.toAbove);
              _whole(tester, figure);

              final label = _rect(tester, lang.toAbove);
              final value = _rect(tester, figure);
              final mark = tester.getRect(find.byKey(_unit));
              final box = tester.getRect(find.byKey(_slot));
              expect(label.bottom, lessThanOrEqualTo(value.top + 0.5), reason: 'the label is the line above the figure');
              expect(_leads(value, mark, arabic: lang.arabic), isTrue, reason: 'the mark closes the figure line');
              expect((mark.center.dy - value.center.dy).abs(), lessThan(3), reason: 'the mark is on the figure line');
              // Both lines are centred on the slot.
              expect(label.center.dx, closeTo(box.center.dx, 1));
              final line = value.expandToInclude(mark);
              expect(line.center.dx, closeTo(box.center.dx, 1));
              expect(label.left, greaterThanOrEqualTo(box.left - 0.01));
              expect(label.right, lessThanOrEqualTo(box.right + 0.01));
              expect(line.left, greaterThanOrEqualTo(box.left - 0.01));
              expect(line.right, lessThanOrEqualTo(box.right + 0.01));
            });
          }
        }

        testWidgets('your own card: each of your two lines is a label over its figure', (tester) async {
          Widget slot(double w) => _onPodium(w, _label(position: 2, isMe: true, score: '80K', gap: '20K', centered: true));
          final fit = await narrowest(tester, slot, [(lang.mine, '80K'), (lang.toAbove, '20K')]);
          await lang.open(tester, slot(fit + 0.5));

          expect(tester.takeException(), isNull);
          final tops = <double>[];
          for (final text in [lang.mine, '80K', lang.toAbove, '20K']) {
            _whole(tester, text);
            tops.add(_rect(tester, text).top);
          }
          expect(tops, [...tops]..sort(), reason: 'your total over its figure, then the step over its figure');
          expect(tops.toSet().length, 4, reason: 'four lines');
        });

        testWidgets('a slot narrower than the sentence: the label gets the dots, the figure and its mark stay whole', (tester) async {
          Widget slot(double w) => _onPodium(w, _label(position: 3, gap: '1', centered: true));
          await lang.open(tester, slot(600));
          final label = _wants(tester, lang.toAbove);
          final group = _wants(tester, '1') + _gap + _unitSize;
          expect(group, lessThan(label - 8), reason: 'the sentence is the widest thing on the card, so this is the slot that cuts it');
          await lang.open(tester, slot(label - 8));

          expect(tester.takeException(), isNull);
          expect(_hasDots(tester, lang.toAbove), isTrue);
          _whole(tester, '1');
        });
      });

      group('a centred label with no width to keep (a pill) stays on one line', () {
        testWidgets('label, colon, figure and mark share a line', (tester) async {
          await lang.open(tester, _inPill(_label(position: 3, gap: '1.2K', centered: true)));

          expect(tester.takeException(), isNull);
          expect(find.text(lang.toAbove), findsNothing, reason: 'the stacked form has no colon; this is the one-line form');
          _whole(tester, toAbove);
          _whole(tester, '1.2K');
          final label = _rect(tester, toAbove);
          final value = _rect(tester, '1.2K');
          expect((label.center.dy - value.center.dy).abs(), lessThan(3), reason: 'one line');
          expect(_leads(label, value, arabic: lang.arabic), isTrue);
        });
      });

      group('the same label, drawn by the boards', () {
        final boards = <String, Widget Function({required bool centered})>{
          'agency': ({required centered}) => AgencyStandingLabel(
                standing: const AgencyStanding(rank: 4, gapText: '1.2K'),
                color: _white,
                textStyle: _ink,
                unitIcon: _unitMark(),
                centered: centered,
              ),
          'family': ({required centered}) => FamilyStandingLabel(
                standing: const FamilyStanding(rank: 4, gapText: '1.2K'),
                color: _white,
                textStyle: _ink,
                unitIcon: _unitMark(),
                centered: centered,
              ),
          'room top': ({required centered}) => RoomTopStandingLabel(
                standing: const RoomTopStanding(rank: 4, gapText: '1.2K'),
                color: _white,
                textStyle: _ink,
                unitIcon: _unitMark(),
                centered: centered,
              ),
        };

        boards.forEach((name, board) {
          testWidgets('$name: a row keeps its whole sentence, a podium stacks it', (tester) async {
            await lang.open(tester, _inRow(600, board(centered: false)));
            final row = _wants(tester, toAbove) + _wants(tester, '1.2K') + _gap + _unitSize;
            await lang.open(tester, _inRow(row + 0.5, board(centered: false)));
            expect(tester.takeException(), isNull);
            _whole(tester, toAbove);
            _whole(tester, '1.2K');

            await lang.open(tester, _onPodium(600, board(centered: true)));
            final podium = [_wants(tester, lang.toAbove), _wants(tester, '1.2K') + _gap + _unitSize].reduce((a, b) => a > b ? a : b);
            await lang.open(tester, _onPodium(podium + 0.5, board(centered: true)));
            expect(tester.takeException(), isNull);
            expect(find.text(toAbove), findsNothing);
            _whole(tester, lang.toAbove);
            _whole(tester, '1.2K');
            expect(_rect(tester, lang.toAbove).bottom, lessThanOrEqualTo(_rect(tester, '1.2K').top + 0.5));
          });
        });
      });
    });
  }

  // The numbers of the ranking boards on a 400 handset, in the app's own font: a podium card is a hundred points wide.
  group('the hundred-point podium of the ranking boards, in English', () {
    testWidgets('the sentence, the figure and its mark all fit', (tester) async {
      const lang = _Lang('English');
      await lang.open(tester, _onPodium(100, _label(position: 3, gap: '1.2K', centered: true)));

      expect(tester.takeException(), isNull);
      expect(find.text('To pass above'), findsOneWidget);
      _whole(tester, 'To pass above');
      _whole(tester, '1.2K');
      expect(_wants(tester, 'To pass above'), lessThan(100), reason: 'the sentence alone is about 66 points at its size');
    });
  });

  group('the other lines of the label are left as they were', () {
    testWidgets('first place and the unranked reader are one line of text, not a label and a figure', (tester) async {
      const lang = _Lang('English');
      await lang.open(tester, _inRow(90, _label(position: 1)));
      expect(find.text('Top 1'), findsOneWidget);
      _whole(tester, 'Top 1');

      await lang.open(tester, _inRow(120, _label(isMe: true)));
      expect(find.text('Not ranked yet'), findsOneWidget);
      _whole(tester, 'Not ranked yet');
      expect(tester.takeException(), isNull);
    });
  });
}
