import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/value_format/value_format.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(initializeDateFormatting);

  test('Arabic reads day month year with no English comma', () {
    final out = formatDate('2026-10-30T10:00:00Z', locale: 'ar');
    expect(out, '30 أكتوبر 2026');
    expect(out.contains(','), isFalse);
  });

  test('English stays October 30, 2026', () {
    expect(formatDate('2026-10-30T10:00:00Z', locale: 'en'), 'October 30, 2026');
  });

  test('no locale follows the app language, not a fixed en', () {
    // AppLanguage.code defaults to en in a bare process.
    expect(formatDate('2026-10-30T10:00:00Z'), 'October 30, 2026');
  });
}
