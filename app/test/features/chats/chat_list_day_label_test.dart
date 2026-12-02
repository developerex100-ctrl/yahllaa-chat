// The time of a row of the chats list reads like WhatsApp: the clock today, "Yesterday", the day's name for the rest of the week, the date after that.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/common/relative_time.dart';
import 'package:general/src/features/chats/presentation/chat_day_separator.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  String at(int daysAgo) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day, 12).subtract(Duration(days: daysAgo));
    return RelativeTime.fromMs(day.millisecondsSinceEpoch);
  }

  test('two to six days ago is the name of that day', () {
    for (var back = 2; back <= 6; back++) {
      final day = DateTime.now().subtract(Duration(days: back));
      expect(at(back), chatWeekdayLabel(day.weekday), reason: '$back days ago');
      expect(at(back), isNot(contains('/')));
    }
  });

  test('a week ago and older is the date', () {
    expect(at(7), matches(RegExp(r'^\d{4}/\d{2}/\d{2}$')));
    expect(at(40), matches(RegExp(r'^\d{4}/\d{2}/\d{2}$')));
  });
}
