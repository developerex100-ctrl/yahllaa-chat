import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/moment_relative_time.dart';
import 'package:general/src/features/moment/presentation/moment_results_label.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_content/moment_content_screen.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/moment_search_screen.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

/// Round 1 fixes of the moments (the review of the design): the loading shape, the empty and no-results panels, the trending title key,
/// the direction of a post's text, the Arabic times, the gap under the composer, the dark menu dots.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  Future<void> open(WidgetTester tester, {bool rtl = false, Map<String, dynamic> arabic = const {}}) async {
    await pumpWalk(tester, const MomentPage(), rtl: rtl, arabic: arabic);
    enterMomentTab();
    await settle(tester);
  }

  void fillTheStrip() => Places.register(
        feedTopStripPlace,
        PlaceEntry(id: 'strip', feature: 'x', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('top_strip_row'), height: 40)}),
      );

  testWidgets('loading: the statuses row is a skeleton when a feature fills the top place, and there is none without one', (tester) async {
    hold.add('GET /moments/feed');
    await open(tester);
    expect(find.byKey(const ValueKey('skeleton_status')), findsNothing, reason: 'no feature in the place: no row, no room');
    await tester.pumpWidget(const SizedBox());
    fillTheStrip();
    await open(tester);
    expect(find.byKey(const ValueKey('skeleton_status')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('skeleton_status'))).height, closeTo(AppStatusCard.ringHeight.w, 0.6), reason: 'the row keeps the height of the 80x140 card, so it does not jump when the cards arrive');
  });

  testWidgets('empty: the design text and a button 186 wide', (tester) async {
    answers['GET /moments/feed'] = feedAnswer(<Object?>[]);
    await open(tester);
    expect(find.text('Follow people or share your first moment'), findsOneWidget);
    expect(find.text('Be the first to share a moment with everyone.'), findsNothing);
    final button = find.byKey(const ValueKey('moment_empty_action'));
    expect(button, findsOneWidget);
    expect(tester.getSize(button).width, closeTo(186, 0.5));
    expect(find.descendant(of: button, matching: find.text('Share a moment')), findsOneWidget);
  });

  testWidgets('no results: the design line, and a Clear search button that empties the box and the search', (tester) async {
    answers['GET /moments/search?q=zzz&page=1'] = searchAnswer([], total: 0);
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('moment_search_entry')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(MomentSearchScreen.pause);
    await settle(tester);
    expect(find.text('No moments match ⁨“zzz”⁩. Try another word.'), findsOneWidget);
    final clear = find.byKey(const ValueKey('moment_empty_action'));
    expect(clear, findsOneWidget);
    expect(find.descendant(of: clear, matching: find.text('Clear search')), findsOneWidget);
    await tester.tap(clear);
    await settle(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
    expect(di<MomentBloc>().state.searchQuery, '');
    expect(find.byKey(const ValueKey('moment_empty_action')), findsNothing);
  });

  testWidgets('a post of English text in an Arabic screen keeps its own direction (first-strong isolate)', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(text: 'Good morning everyone, the sunset was unreal.')]);
    await open(tester, rtl: true);
    final body = find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('Good morning everyone'));
    expect(body, findsWidgets);
    final plain = tester.widget<RichText>(body.first).text.toPlainText();
    expect(plain.startsWith('⁨'), isTrue);
    expect(plain.endsWith('.⁩'), isTrue);
  });

  testWidgets('the card menu dots take the primary ink, not the quiet one', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
    await open(tester);
    final icon = tester.widget<AppSvgIcon>(find.descendant(of: find.byKey(const ValueKey('moment_card_menu')), matching: find.byType(AppSvgIcon)));
    expect(icon.color, AppRole.textPrimary);
  });

  test('MomentItem is the profile row only: no flag for the other branch and no chat button of the old feed', () {
    final source = File('lib/src/features/moment/presentation/view/widgets/moment_item.dart').readAsStringSync();
    expect(source.contains('isProfile'), isFalse);
    expect(source.contains('chats.open'), isFalse);
  });

  group('the times in Arabic have four shapes', () {
    final ar = <String, dynamic>{
      'A minute ago': 'منذ دقيقة',
      'Two minutes ago': 'منذ دقيقتين',
      '{count} minutes ago': 'منذ {count} دقائق',
      '{count} min ago': 'منذ {count} دقيقة',
      'Two hours ago': 'منذ ساعتين',
      '{count} hours ago': 'منذ {count} ساعات',
      '{count} h ago': 'منذ {count} ساعة',
    };
    final now = DateTime(2026, 11, 6, 12);
    String ago(Duration d, String locale) => momentRelativeTime(now.subtract(d).toUtc().toIso8601String(), locale: locale, now: now);

    test('arabic', () {
      Localization.load(const Locale('ar'), translations: Translations(ar));
      expect(ago(const Duration(minutes: 1), 'ar'), 'منذ دقيقة');
      expect(ago(const Duration(minutes: 2), 'ar'), 'منذ دقيقتين');
      expect(ago(const Duration(minutes: 5), 'ar'), 'منذ 5 دقائق');
      expect(ago(const Duration(minutes: 11), 'ar'), 'منذ 11 دقيقة');
      expect(ago(const Duration(hours: 2), 'ar'), 'منذ ساعتين');
      expect(ago(const Duration(hours: 5), 'ar'), 'منذ 5 ساعات');
      expect(ago(const Duration(hours: 12), 'ar'), 'منذ 12 ساعة');
    });

    test('english keeps one shape', () {
      Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));
      expect(ago(const Duration(minutes: 5), 'en'), '5 min ago');
      expect(ago(const Duration(minutes: 1), 'en'), '1 min ago');
    });
  });

  group('round 2', () {
    test('the results line has four Arabic shapes and an English one', () {
      Localization.load(const Locale('ar'), translations: Translations(<String, dynamic>{
        '1 result for {query}': 'نتيجة واحدة لـ {query}',
        'Two results for {query}': 'نتيجتان لـ {query}',
        '{count} results for {query}': '{count} نتائج لـ {query}',
        '{count} results found for {query}': '{count} نتيجة لـ {query}',
      }));
      expect(momentResultsLabel(1, 'ك', locale: 'ar'), 'نتيجة واحدة لـ ⁨“ك”⁩');
      expect(momentResultsLabel(2, 'ك', locale: 'ar'), 'نتيجتان لـ ⁨“ك”⁩');
      expect(momentResultsLabel(3, 'morning', locale: 'ar'), '3 نتائج لـ ⁨“morning”⁩', reason: 'an English word in the Arabic line keeps its own direction');
      expect(momentResultsLabel(10, 'ك', locale: 'ar'), '10 نتائج لـ ⁨“ك”⁩');
      expect(momentResultsLabel(11, 'ك', locale: 'ar'), '11 نتيجة لـ ⁨“ك”⁩');
      Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));
      expect(momentResultsLabel(3, 'a', locale: 'en'), '3 results for ⁨“a”⁩');
      expect(momentResultsLabel(1, 'a', locale: 'en'), '1 result for ⁨“a”⁩');
    });

    testWidgets('the empty title is the design size (20 or more)', (tester) async {
      answers['GET /moments/feed'] = feedAnswer(<Object?>[]);
      await open(tester);
      final style = tester.widget<Text>(find.text('Follow people or share your first moment')).style!;
      expect(style.fontSize, greaterThanOrEqualTo(20));
    });

    testWidgets('no results: the icon sits under the search row, not in the middle of the page', (tester) async {
      answers['GET /moments/search?q=zzz&page=1'] = searchAnswer([], total: 0);
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('moment_search_entry')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(MomentSearchScreen.pause);
      await settle(tester);
      expect(tester.getTopLeft(find.byKey(const ValueKey('quiet_disc'))).dy, lessThan(220));
    });

    testWidgets('the results line has 24 units under it before the first card', (tester) async {
      answers['GET /moments/search?q=morning&page=1'] = searchAnswer([serverMoment(id: 8, text: 'Good morning all')], total: 3);
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('moment_search_entry')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'morning');
      await tester.pump(MomentSearchScreen.pause);
      await settle(tester);
      final gap = tester.getTopLeft(find.byKey(const ValueKey('feed_post_card'))).dy - tester.getBottomLeft(find.byKey(const ValueKey('moment_search_count'))).dy;
      expect(gap, greaterThanOrEqualTo(24));
    });

    testWidgets('the card menu dots are 28 units', (tester) async {
      answers['GET /moments/feed'] = feedAnswer([serverMoment()]);
      await open(tester);
      final icon = tester.widget<AppSvgIcon>(find.descendant(of: find.byKey(const ValueKey('moment_card_menu')), matching: find.byType(AppSvgIcon)));
      expect(icon.size, greaterThanOrEqualTo(28));
    });

    testWidgets('a double tap pops the heart to about 100 units at its peak', (tester) async {
      answers['GET /moments/feed'] = feedAnswer([serverMoment(images: ['moments/a.png'])]);
      answers['POST /moment/5/like'] = envelope(null, message: 'Success');
      await open(tester);
      final media = find.byKey(const ValueKey('feed_post_media'));
      await tester.tap(media);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(media);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final hearts = find.descendant(of: find.byKey(const ValueKey('heart_burst')), matching: find.byType(AppSvgIcon));
      final w = tester.getBottomRight(hearts.last).dx - tester.getTopLeft(hearts.last).dx;
      expect(w, greaterThanOrEqualTo(100));
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
