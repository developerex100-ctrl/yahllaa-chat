import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/web_view/web_view_bridge.dart';

/// A page in the in-app web view may send commands only when the page the web view is on (read on the Dart side) is the app's own
/// server or an allowlisted host, over https.
void main() {
  const base = 'https://api.example.com/api';
  late List<String> got;

  Map<String, bool> sent(String? page, {String message = 'host_agency:7'}) =>
      {'ran': WebViewBridge.run(message, pageUrl: page, baseUrl: base)};

  setUp(() {
    got = [];
    WebViewBridge.clearCommands();
    WebViewBridge.command('host_agency:', got.add);
    WebViewBridge.command('open_cp_bind:', got.add);
  });
  tearDown(WebViewBridge.clearCommands);

  test('a page of the own server runs the command, whatever the command is', () {
    expect(sent('https://api.example.com/events/1?x=2')['ran'], isTrue);
    expect(sent('https://API.example.com/forms', message: 'open_cp_bind:9')['ran'], isTrue);
    expect(got, ['7', '9']);
  });

  test('a page of another domain is ignored', () {
    for (final page in [
      'https://evil.example.org/p',
      'https://api.example.com.evil.org/p',
      'https://sub.api.example.com/p',
      'https://api.example.com@evil.org/p',
      'https://evil.org/?u=https://api.example.com/',
      'https://api.example.com:8443/p',
    ]) {
      expect(sent(page)['ran'], isFalse, reason: page);
    }
    expect(got, isEmpty);
  });

  test('a redirect to another domain is judged on the page it ended on', () {
    // the own server page redirected away: the web view's url is now the other host
    expect(sent('https://api.example.com/events/1')['ran'], isTrue);
    expect(sent('https://evil.example.org/landed')['ran'], isFalse);
    expect(got, ['7']);
  });

  test('file, data, about, javascript, plain http and no page are ignored', () {
    for (final page in [
      'file:///sdcard/a.html',
      'data:text/html,<script></script>',
      'about:blank',
      'javascript:alert(1)',
      'http://api.example.com/events/1',
      '',
      null,
    ]) {
      expect(sent(page)['ran'], isFalse, reason: '$page');
    }
    expect(got, isEmpty);
  });

  test('an allowlisted host may send commands, exactly that host over https', () {
    WebViewBridge.trustHost('Pay.Partner.com');
    expect(sent('https://pay.partner.com/x')['ran'], isTrue);
    expect(sent('https://partner.com/x')['ran'], isFalse);
    expect(sent('https://a.pay.partner.com/x')['ran'], isFalse);
    expect(sent('http://pay.partner.com/x')['ran'], isFalse);
    expect(sent('http://pay.partner.com:443/x')['ran'], isFalse);
    expect(sent('https://pay.partner.com:8443/x')['ran'], isFalse);
  });

  test('a malformed allowlist entry trusts nobody', () {
    for (final bad in ['', ' ', 'https://pay.partner.com', 'pay.partner.com/x', 'a@b.com', 'pay.partner.com:443']) {
      WebViewBridge.trustHost(bad);
    }
    expect(sent('https://pay.partner.com/x')['ran'], isFalse);
  });

  test('an unset base trusts no page of its own server', () {
    expect(WebViewBridge.run('host_agency:7', pageUrl: 'https://api.example.com/x', baseUrl: ''), isFalse);
  });

  test('a url with user info is not trusted', () {
    expect(sent('https://user:pw@api.example.com/x')['ran'], isFalse);
    expect(sent('https://api.example.com@api.example.com/x')['ran'], isFalse);
    expect(WebViewBridge.isTrustedPage('https://u@api.example.com/x', baseUrl: base), isFalse);
  });

  group('nonce', () {
    const nonce = 'abc123';
    late List<String> profiles;

    bool handle(String raw, {String? n = nonce, String? page = 'https://api.example.com/e'}) =>
        WebViewBridge.handleAppMessage(raw,
            nonce: n, pageUrl: page, baseUrl: base, openProfile: profiles.add);

    setUp(() => profiles = []);

    test('close_page from a trusted page with the nonce closes the page', () {
      var closed = 0;
      bool close(String raw, {String? n = nonce, String? page = 'https://api.example.com/e'}) =>
          WebViewBridge.handleAppMessage(raw, nonce: n, pageUrl: page, baseUrl: base, openProfile: profiles.add, closePage: () => closed++);
      expect(WebViewBridge.closePageMessage, 'close_page');
      expect(close('$nonce|close_page'), isTrue);
      expect(closed, 1);
      // untrusted page, wrong or missing nonce, a look-alike message: ignored
      expect(close('$nonce|close_page', page: 'https://evil.example.org/p'), isFalse);
      expect(close('$nonce|close_page', page: null), isFalse);
      expect(close('zzz|close_page'), isFalse);
      expect(close('close_page'), isFalse);
      expect(close('$nonce|close_page:1'), isFalse);
      expect(closed, 1);
      expect(WebViewBridge.jsCondition('msg'), contains("msg === 'close_page'"));
    });

    test('the right nonce lets the command and the profile opener through', () {
      expect(handle('$nonce|host_agency:7'), isTrue);
      expect(handle('$nonce|open_profile:55'), isTrue);
      expect(got, ['7']);
      expect(profiles, ['55']);
    });

    test('a message with a wrong nonce is ignored', () {
      expect(handle('zzz|host_agency:7'), isFalse);
      expect(handle('zzz|open_profile:55'), isFalse);
      expect(handle('${nonce}x|open_profile:55'), isFalse);
      expect(got, isEmpty);
      expect(profiles, isEmpty);
    });

    test('a message with no nonce is ignored', () {
      expect(handle('host_agency:7'), isFalse);
      expect(handle('open_profile:55'), isFalse);
      expect(handle('|open_profile:55'), isFalse);
      expect(got, isEmpty);
      expect(profiles, isEmpty);
    });

    test('with no nonce set for the page (untrusted / new load) nothing passes', () {
      expect(handle('$nonce|open_profile:55', n: null), isFalse);
      expect(handle('open_profile:55', n: null), isFalse);
      expect(handle('host_agency:7', n: null), isFalse);
      expect(handle('open_profile:55', n: ''), isFalse);
      expect(handle('|open_profile:55', n: ''), isFalse);
      expect(profiles, isEmpty);
    });

    test('a right nonce from an untrusted page still does nothing (open_profile guard)', () {
      expect(handle('$nonce|open_profile:55', page: 'https://evil.example.org/p'), isFalse);
      expect(handle('$nonce|open_profile:55', page: null), isFalse);
      expect(handle('$nonce|host_agency:7', page: 'https://evil.example.org/p'), isFalse);
      expect(profiles, isEmpty);
      expect(got, isEmpty);
    });

    test('a message that itself contains | keeps its tail', () {
      expect(WebViewBridge.unwrap('$nonce|a|b', nonce), 'a|b');
    });

    test('every page load gets its own random nonce', () {
      final a = WebViewBridge.newNonce();
      final b = WebViewBridge.newNonce();
      expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(a, isNot(b));
    });

    test('the injected script holds the nonce and the origin check', () {
      final js = WebViewBridge.listenerScript(nonce);
      expect(js, contains("const nonce = 'abc123'"));
      expect(js, contains("AppChannel.postMessage(nonce + '|' + msg)"));
      expect(js, contains('event.origin === window.location.origin'));
      expect(js, contains("msg.startsWith('open_profile:')"));
      expect(js, contains("msg.startsWith('host_agency:')"));
    });
  });

  group('pageResult', () {
    late List<String> seen;
    setUp(() {
      seen = [];
      WebViewBridge.onPageResult((c, url, html) {
        seen.add(url);
        return true;
      });
    });

    void result(String url, {String? b = base}) =>
        WebViewBridge.pageResult(_FakeContext(), url, '{"status":true}', baseUrl: b);

    test('a page of the own server is read', () {
      result('https://api.example.com/pay/done');
      expect(seen, ['https://api.example.com/pay/done']);
    });

    test('a foreign page that has the domain in its query or host shows no result', () {
      result('https://evil.example.org/?u=api.example.com');
      result('https://evil.example.org/api.example.com');
      result('https://api.example.com.evil.org/x');
      result('http://api.example.com/x');
      expect(seen, isEmpty);
    });

    test('an empty base reads no page', () {
      result('https://anything.example.org/x', b: '');
      expect(seen, isEmpty);
    });
  });

  test('the web view routes every message through handleAppMessage with a per-load nonce', () {
    final src = File('lib/src/components/web_view/web_view_events.dart').readAsStringSync();
    expect(src.contains('currentUrl()'), isTrue);
    expect(src.contains('WebViewBridge.handleAppMessage('), isTrue);
    expect(src.contains('WebViewBridge.newNonce()'), isTrue);
    expect(src.contains('domainURL'), isFalse);
    expect(src.contains('final nonce = _nonce;'), isTrue);
    expect(src.contains('nonce: nonce,'), isTrue);
    expect('onMessageReceived: (message) => _onAppMessage('.allMatches(src).length, 2);
    // one delegate serves a page the view loads itself and a preloaded one, so the nonce is dropped at the one page start
    expect('_nonce = null;'.allMatches(src).length, 1);
  });
}

class _FakeContext extends Fake implements BuildContext {}
