import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/web_view/open_event_page.dart';

/// A server page is told the app's theme and language; another host's page is not touched.
void main() {
  const base = 'https://api.example.com/api';
  Map<String, String> q(String u) => Uri.parse(u).queryParameters;

  test('own server page gets theme and lang, keeps its own query', () {
    final p = q(withAppLook('https://api.example.com/e/1?x=2', baseUrl: base, dark: false, lang: 'ar'));
    expect(p['theme'], 'light');
    expect(p['lang'], 'ar');
    expect(p['x'], '2');
  });

  test('dark app sends dark', () {
    expect(q(withAppLook('https://api.example.com/e', baseUrl: base, dark: true, lang: 'en'))['theme'], 'dark');
  });

  test('a link already carrying theme or lang keeps them', () {
    final p = q(withAppLook('https://api.example.com/e?theme=light&lang=fr', baseUrl: base, dark: true, lang: 'en'));
    expect(p['theme'], 'light');
    expect(p['lang'], 'fr');
  });

  test('other host, http, other port, bad base: untouched', () {
    for (final u in ['https://evil.com/e', 'https://api.example.com.evil.com/e', 'http://api.example.com/e', 'https://api.example.com:8443/e']) {
      expect(withAppLook(u, baseUrl: base, dark: true, lang: 'en'), u);
    }
    expect(withAppLook('https://api.example.com/e', baseUrl: '/api', dark: true, lang: 'en'), 'https://api.example.com/e');
  });

  test('event page url carries theme too', () {
    expect(q(eventPageUrl('https://api.example.com/e', baseUrl: base))['theme'], isNotNull);
  });
}
