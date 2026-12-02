import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/personal_data/personal_data_places.dart';
import 'package:general/src/features/profile/personal_data/personal_data_strings.dart';

/// The sign-up form refuses a person under 18 on today's date: a birthday still to come this year counts a year less.
void main() {
  String? check(String birthday) {
    final fn = birthdayFieldEntry.data['check']! as String? Function(Map<String, String>);
    return fn({birthdayFieldKey: birthday});
  }

  String ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  test('no date asks for one', () {
    expect(check(''), PersonalDataStrings.selectBirthday);
  });

  test('a text that is not a date is refused as under age', () {
    expect(check('not-a-date'), PersonalDataStrings.userUnder18);
  });

  test('a child is refused', () {
    expect(check(ymd(DateTime(today.year - 10, today.month, today.day))), PersonalDataStrings.userUnder18);
  });

  // On 31 December tomorrow is next year, and "a birthday still to come this year" does not exist.
  final tomorrow = today.add(const Duration(days: 1));
  test('18 tomorrow is still refused: the birthday of this year has not come', () {
    expect(check(ymd(DateTime(today.year - 18, tomorrow.month, tomorrow.day))), PersonalDataStrings.userUnder18);
  }, skip: tomorrow.year != today.year);

  test('18 today is allowed', () {
    expect(check(ymd(DateTime(today.year - 18, today.month, today.day))), isNull);
  });

  test('an adult is allowed, and Arabic digits are read as digits', () {
    expect(check(ymd(DateTime(today.year - 30, 5, 5))), isNull);
    expect(check('١٩٩٠-٠٥-٠٥'), isNull);
  });
}
