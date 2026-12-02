import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/web_view/web_view_load.dart';
import 'package:general/src/core/index.dart';

/// An event page opens on the kit loader and goes at its first content: no "Opening Link" screen, no fixed timer, a retry when the load failed.
void main() {
  group('WebViewLoadState', () {
    test('is shown at the first content, before the page finished', () {
      final s = WebViewLoadState()..started();
      s.onProgress(WebViewLoadState.shownAtProgress - 1);
      expect(s.shown, isFalse);
      s.onProgress(WebViewLoadState.shownAtProgress);
      expect(s.shown, isTrue);
      expect(s.progress, WebViewLoadState.shownAtProgress);
    });

    test('is shown when the page finishes even if no progress came', () {
      final s = WebViewLoadState()..started();
      s.finished();
      expect(s.shown, isTrue);
      expect(s.progress, 100);
    });

    test('a page started drops the shown flag again', () {
      final s = WebViewLoadState()..finished();
      s.started();
      expect(s.shown, isFalse);
      expect(s.progress, 0);
    });

    test('a failed main frame shows the failure and later progress does not hide it; started clears it', () {
      final s = WebViewLoadState()..started();
      s.fail();
      s.onProgress(100);
      s.finished();
      expect(s.failed, isTrue);
      expect(s.shown, isFalse);
      s.started();
      expect(s.failed, isFalse);
    });

    test('a callback after dispose changes nothing and does not throw', () {
      final s = WebViewLoadState()..started();
      s.dispose();
      s.onProgress(80);
      s.finished();
      s.fail();
      s.started();
      expect(s.shown, isFalse);
      expect(s.progress, 0);
    });

    test('a preloaded page starts shown', () {
      expect(WebViewLoadState(loaded: true).shown, isTrue);
    });
  });

  group('WebViewLoadOverlay', () {
    Widget host(WebViewLoadState s, VoidCallback retry) =>
        ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: Scaffold(body: Stack(children: [WebViewLoadOverlay(state: s, onRetry: retry)]))));

    testWidgets('loader while nothing is shown, a thin bar after, nothing at 100', (tester) async {
      final s = WebViewLoadState()..started();
      await tester.pumpWidget(host(s, () {}));
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byKey(const ValueKey('web_view_progress')), findsOneWidget);

      s.onProgress(70);
      await tester.pump();
      expect(find.byType(AppLoading), findsNothing);
      expect(find.byKey(const ValueKey('web_view_progress')), findsOneWidget);

      s.finished();
      await tester.pump();
      expect(find.byType(AppLoading), findsNothing);
      expect(find.byKey(const ValueKey('web_view_progress')), findsNothing);
    });

    testWidgets('a failed load says so and the button asks to load again', (tester) async {
      final s = WebViewLoadState()..started();
      var retried = 0;
      await tester.pumpWidget(host(s, () => retried++));
      s.fail();
      await tester.pump();
      expect(find.byType(AppLoading), findsNothing);
      expect(find.byType(AppButton), findsOneWidget);
      await tester.tap(find.byType(AppButton));
      expect(retried, 1);
    });
  });

  group('the web view component', () {
    final dir = Directory('lib/src/components/web_view');

    test('has no Opening Link page', () {
      expect(File('${dir.path}/opening_link_page.dart').existsSync(), isFalse);
      for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final src = f.readAsStringSync();
        expect(src.contains('OpeningLinkPage'), isFalse, reason: f.path);
        expect(src.contains('default browser'), isFalse, reason: f.path);
      }
    });

    test('nothing in the component clears or bypasses the web view cache (event pages and their assets are cached on the phone)', () {
      for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final src = f.readAsStringSync();
        for (final w in ['clearCache', 'clearLocalStorage', 'setCacheMode', 'LOAD_NO_CACHE', 'LOAD_CACHE_ELSE_NETWORK']) {
          expect(src.contains(w), isFalse, reason: '${f.path} $w');
        }
      }
    });

    test('the page host holds no timer and no content-polling', () {
      final src = File('${dir.path}/web_view_events.dart').readAsStringSync();
      expect(src.contains('Timer'), isFalse);
      expect(src.contains('visibleElements'), isFalse);
      expect(src.contains('onProgress: _load.onProgress'), isTrue);
      expect(src.contains('_load.fail()'), isTrue);
      expect(src.contains('void _retry() {\n    _load.started();') || src.contains('void _retry() {\r\n    _load.started();'), isTrue);
    });

    test('the phone back goes back inside the page, else closes it; the page can close itself', () {
      final src = File('${dir.path}/web_view_events.dart').readAsStringSync();
      expect(src.contains('canPop: false'), isTrue);
      expect(src.contains('canGoBack()'), isTrue);
      expect(src.contains('goBack()'), isTrue);
      expect(src.contains('closePage: _close'), isTrue);
    });
  });
}
