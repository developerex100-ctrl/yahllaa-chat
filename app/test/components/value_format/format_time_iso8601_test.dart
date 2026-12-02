import 'package:general/src/components/value_format/value_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:general/src/core/index.dart';

/// Removing TimestampsWithTimezone from the models changed what the API puts
/// on the wire: `created_at` went from "2026-09-05 10:30:00" to Laravel's
/// default ISO-8601 ("2026-09-05T10:30:00.000000Z").
///
/// formatTime() parsed only the first shape and its outer catch
/// returns the input unchanged on failure, so the break was silent: the five
/// screens that call it (charge details, transaction details, member
/// charge history, host details, official messages) would have rendered the
/// raw timestamp instead of a formatted time, with nothing thrown.
///
/// These assert the parse succeeds, not the exact rendering: the output is
/// formatted in the active locale and converted to the device's zone, so
/// pinning a literal here would test the test machine, not the fix.
void main() {
  // formatTime() formats in the active language and degrades to returning its
  // input when intl has no symbols for that locale - which is every locale in
  // a bare test process. Without this the assertions below would pass on the
  // fallback path and prove nothing about parsing.
  setUpAll(initializeDateFormatting);

  group('formatTime reads what the API actually sends', () {
    test('ISO-8601 with Z is formatted, not echoed back', () {
      const iso = '2026-09-05T10:30:00.000000Z';
      final out = formatTime(iso);

      expect(out, isNot(iso), reason: 'echoing the input means the parse threw');
      expect(out, isNot(contains('T')));
      expect(out, isNot(contains('Z')));
      expect(out, contains('2026-09-05'));
    });

  });
}
