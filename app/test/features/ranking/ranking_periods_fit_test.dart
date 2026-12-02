import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/components/rank_board_view.dart';

import '../../support/golden_fonts.dart';
import '../../support/translation_files.dart';

/// The four period tabs of a board (Hourly, Daily, Weekly, Monthly) on a narrow phone: Dina found "Monthly" cut (11-18). Every label is read whole
/// (no overflow, the label inside its own tab, drawn at 12 or more) at 320, 360 and 390, in English and Arabic, at text x1 and x1.3. When the four
/// equal tabs cannot hold the words the bar scrolls instead of shrinking or cutting them.
class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final TabController c = TabController(length: 4, vsync: this);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF3A4A66),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: RankPeriods(controller: c),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_periods_fit').path);
  setUpAll(() async => Hive.openBox(KeysManager.USER_BOX));
  setUpAll(() async => loadGoldenFonts());

  Future<void> open(
    WidgetTester tester, {
    required double width,
    required String lang,
    required double scale,
  }) async {
    await tester.runAsync(() async {
      await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, lang);
      Localization.load(
        Locale(lang),
        translations: Translations(translationsOf(lang)),
      );
    });
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder:
            (_, __) => MaterialApp(
              locale: Locale(lang),
              theme: LightTheme.theme,
              builder:
                  (context, child) => Directionality(
                    textDirection:
                        lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: TextScaler.linear(scale)),
                      child: child!,
                    ),
                  ),
              home: const _Host(),
            ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final lang in ['en', 'ar']) {
    for (final width in [320.0, 360.0, 390.0]) {
      for (final scale in [1.0, 1.3]) {
        final at = '${width.toInt()} $lang x$scale';
        testWidgets(
          '$at: every period label is whole, inside its tab, drawn at 12 or more',
          (tester) async {
            await open(tester, width: width, lang: lang, scale: scale);
            final tabs = find.descendant(
              of: find.byType(RankPeriods),
              matching: find.byType(Tab),
            );
            expect(tabs, findsNWidgets(4));
            final bar = tester.getRect(find.byType(RankPeriods));
            for (var i = 0; i < 4; i++) {
              final tab = tester.getRect(tabs.at(i));
              final label = find.descendant(
                of: tabs.at(i),
                matching: find.byType(Text),
              );
              final text = tester.getRect(label);
              final para = tester.renderObject<RenderParagraph>(label);
              final style =
                  tester.widget<Text>(label).style ??
                  DefaultTextStyle.of(tester.element(label)).style;
              final drawn =
                  (style.fontSize ?? 14) * (text.width / para.size.width);
              expect(para.didExceedMaxLines, isFalse, reason: 'tab $i is cut');
              expect(
                text.width,
                lessThanOrEqualTo(tab.width + 0.01),
                reason:
                    'tab $i: label ${text.width} wider than its tab ${tab.width}',
              );
              expect(
                drawn,
                greaterThanOrEqualTo(12),
                reason: 'tab $i drawn at $drawn',
              );
              expect(text.left, greaterThanOrEqualTo(bar.left - 0.01));
              expect(text.right, lessThanOrEqualTo(bar.right + 0.01));
            }
            final thrown = tester.takeException();
            expect(thrown, isNull, reason: '$thrown');
          },
        );
      }
    }
  }

  // The bar scrolls when the four equal sections cannot hold the words; at 320 that is the real answer per language and text scale.
  const scrollsAt320 = {'en x1.0': false, 'en x1.3': true, 'ar x1.0': false, 'ar x1.3': false};
  for (final lang in ['en', 'ar']) {
    for (final scale in [1.0, 1.3]) {
      final key = '$lang x$scale';
      testWidgets('320 $key: the bar scrolls = ${scrollsAt320[key]}, and every label is drawn at 12 or more', (tester) async {
        await open(tester, width: 320, lang: lang, scale: scale);
        expect(tester.widget<TabBar>(find.byType(TabBar)).isScrollable, scrollsAt320[key]);
        final tabs = find.descendant(of: find.byType(RankPeriods), matching: find.byType(Tab));
        for (var i = 0; i < 4; i++) {
          final label = find.descendant(of: tabs.at(i), matching: find.byType(Text));
          final style = tester.widget<Text>(label).style ?? DefaultTextStyle.of(tester.element(label)).style;
          expect(style.fontSize, greaterThanOrEqualTo(12), reason: 'tab $i');
        }
      });
    }
  }

  for (final lang in ['en', 'ar']) {
    testWidgets(
      '320 $lang x2.0: the four words cannot share the bar, so it scrolls: no word is cut, and the last one scrolls into view',
      (tester) async {
        await open(tester, width: 320, lang: lang, scale: 2.0);
        final tabs = find.descendant(
          of: find.byType(RankPeriods),
          matching: find.byType(Tab),
        );
        expect(tester.widget<TabBar>(find.byType(TabBar)).isScrollable, isTrue);
        for (var i = 0; i < 4; i++) {
          final label = find.descendant(
            of: tabs.at(i),
            matching: find.byType(Text),
          );
          expect(
            tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
            isFalse,
            reason: 'tab $i is cut',
          );
        }
        tester.state<_HostState>(find.byType(_Host)).c.animateTo(3);
        await tester.pumpAndSettle();
        final bar = tester.getRect(find.byType(TabBar));
        final last = tester.getRect(
          find.descendant(of: tabs.at(3), matching: find.byType(Text)),
        );
        expect(last.left, greaterThanOrEqualTo(bar.left - 0.01));
        expect(last.right, lessThanOrEqualTo(bar.right + 0.01));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final lang in ['en', 'ar']) {
    for (final width in [320.0, 360.0]) {
      testWidgets('golden ${width.toInt()} $lang', (tester) async {
        await open(tester, width: width, lang: lang, scale: 1.3);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            'goldens/ranking_periods/periods_${width.toInt()}_$lang.png',
          ),
        );
      });
    }
  }
}
