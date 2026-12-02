import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:general/src/features/chats/common/relative_time.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  test('a time a few minutes old is the clock face, never "N minutes ago" with a broken plural', () {
    final six = DateTime.now().subtract(const Duration(minutes: 6));
    final label = RelativeTime.fromMs(six.millisecondsSinceEpoch);
    expect(label.toLowerCase(), isNot(contains('ago')));
    expect(label, isNot(contains('منذ')));
  });

  test('the clock face has hours and minutes only: no seconds', () {
    final label = ChatTime.label('2026-11-03 06:55:10');
    expect(RegExp(r':').allMatches(label).length, 1, reason: label);
    expect(ChatTime.label('2:47 PM'), '2:47 PM');
  });
}
