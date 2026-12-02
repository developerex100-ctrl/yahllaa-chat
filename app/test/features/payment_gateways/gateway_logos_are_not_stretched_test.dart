import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A payment method's logo is a square tile with the mark inside: drawn with `BoxFit.fill` it is stretched, with `BoxFit.cover` it is cut.
/// The agent's own methods (the card, the row of the editor, the strip of a list card) draw the logo with `BoxFit.contain`.
///
/// PAYMENT_FEATURES_SRC points at another `lib/src/features` (the red-on-the-parent run reads the files of the parent commit).
String _src(String relative) {
  final root = Platform.environment['PAYMENT_FEATURES_SRC'] ?? 'lib/src/features';
  return File('$root/$relative').readAsStringSync();
}

void main() {
  test('every picture of an agent\'s payment method is contained, never stretched nor cut', () {
    final source = _src('payment_gateways/presentation/charge_agency/agency_payment_methods_section.dart');
    final calls = RegExp(r'EntityImage\(image: EndPoints\.getImage\((m|method)\.image\)[^;]*?\)').allMatches(source).map((m) => m.group(0)!).toList();

    expect(calls.length, 3, reason: 'the card, the editor row and the strip');
    for (final call in calls) {
      expect(call, contains('boxFit: BoxFit.contain'));
      expect(call, isNot(contains('BoxFit.fill')));
      expect(call, isNot(contains('BoxFit.cover')));
    }
  });
}
