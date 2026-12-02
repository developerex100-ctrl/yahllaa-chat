import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/web_view/open_event_page.dart';

/// The person's token goes only to a page of the app's own server, over TLS.
void main() {
  const base = 'https://api.example.com/api';
  bool hasToken(String url) => Uri.parse(url).queryParameters.containsKey('token');

  test('a page of the own server over https gets the session', () {
    final url = eventPageUrl('https://api.example.com/events/1?x=2', baseUrl: base);
    expect(hasToken(url), isTrue);
    expect(Uri.parse(url).queryParameters['x'], '2');
    expect(hasToken(eventPageUrl('https://API.Example.com/e', baseUrl: base)), isTrue);
  });

  test('another host gets no token and is opened as it is', () {
    for (final other in [
      'https://evil.example.org/p?x=1',
      'https://api.example.com.evil.org/p',
      'https://evil.org/@api.example.com',
      'https://api.example.com@evil.org/p',
      'https://sub.api.example.com/p',
    ]) {
      expect(eventPageUrl(other, baseUrl: base), other);
    }
  });

  test('plain http gets no token even on the own host, nor another port', () {
    expect(hasToken(eventPageUrl('http://api.example.com/e', baseUrl: base)), isFalse);
    expect(hasToken(eventPageUrl('https://api.example.com:8443/e', baseUrl: base)), isFalse);
  });

  test('an unset or unreadable base gives no one a token', () {
    expect(hasToken(eventPageUrl('https://api.example.com/e', baseUrl: '/api')), isFalse);
    expect(hasToken(eventPageUrl('https://api.example.com/e', baseUrl: '')), isFalse);
  });
}
