import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The moment feature reaches gifts only through the core ports
/// (the `gift.open` action and the `gift.host` place), never through the gift or room
/// feature files, and its gift button exists only when a gift surface does.
void main() {
  const base = 'lib/src/features/moment';
  final transport = File('$base/presentation/moment_gift_transport.dart');
  final screen = File(
      '$base/presentation/view/component/moment_content/moment_content_screen.dart');

  final forbidden = RegExp(
      r"import\s+'[^']*features/(gift|room)/[^']*'|GiftDisplayStack|GiftSendBloc|GiftScreen\(");

  test('no moment file imports the gift or room feature', () {
    final offenders = <String>[];
    for (final f in Directory(base).listSync(recursive: true)) {
      if (f is File && f.path.endsWith('.dart')) {
        final m = forbidden.firstMatch(f.readAsStringSync());
        if (m != null) offenders.add('${f.path}: ${m.group(0)}');
      }
    }
    expect(offenders, isEmpty);
  });

  test('the transport hands the gift feature plain values and imports no gift contract', () {
    final s = transport.readAsStringSync();
    expect(s, contains('Map<String, Object?> get values'));
    expect(s, isNot(contains('implements GiftTransport')));
    expect(s, isNot(contains('features/gift/')));
  });

  test('screen hosts and opens gifts through the gift places', () {
    final s = screen.readAsStringSync();
    expect(s, contains("Places.entry('gift.host', 'gift')"));
    expect(s, contains('onSent:'));
    expect(s, contains('onMomentGiftSent(context'));
    expect(s, contains("Places.call('gift.open'"));
    expect(s, contains("isTextEmpty && Places.entries('gift.open').isNotEmpty"));
  });
}
