// The time a worn item has left is written in the language of the app, from the feature's own texts: "14 mo 1 d" in English, "14 شهر 1 يوم" in Arabic.
// It was "14m 1d 1h 2m" in every language: units typed into the code, and one letter for both months and minutes. And a count takes the form its
// language gives it: Arabic says "شهر", "شهران", "3 أشهر", "11 شهرًا", not "3 شهر" and "5 ساعة".
import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_time_left.dart';

import '../../support/translation_files.dart';
import 'support/store_screens.dart';

void main() {
  late Directory tmp;
  setUpAll(() async => tmp = await openStoreHive());
  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  /// The date a worn item's clock ends at, [from] now, as the server writes it. Half a minute on top so the minutes do not tick over while the test runs.
  String endsIn({int days = 0, int hours = 0, int minutes = 0}) {
    final end = DateTime.now().toUtc().add(Duration(days: days, hours: hours, minutes: minutes, seconds: 30));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${end.year}-${two(end.month)}-${two(end.day)} ${two(end.hour)}:${two(end.minute)}:${two(end.second)}';
  }

  void load(String code) => Localization.load(Locale(code), translations: Translations(code == 'en' ? const {} : {for (final e in translationsOf(code).entries) e.key: e.value.toString()}));

  Future<void> speak(String code) async {
    await HiveManager().saveData(KeysManager.USER_BOX, KeysManager.LANG_CODE_KEY, code);
    load(code);
  }

  group('English', () {
    setUp(() => speak('en'));

    test('shows the two largest units, each spelled so that a month and a minute differ', () {
      expect(getTimeDifference(endsIn(days: 30 * 14 + 1, hours: 1, minutes: 2)), '14 mo 1 d');
      expect(getTimeDifference(endsIn(days: 3, hours: 4, minutes: 5)), '3 d 4 h');
      expect(getTimeDifference(endsIn(hours: 5, minutes: 7)), '5 h 7 min');
    });

    test('skips a unit that is zero and keeps the next two', () {
      expect(getTimeDifference(endsIn(days: 60, minutes: 5)), '2 mo 5 min');
      expect(getTimeDifference(endsIn(minutes: 7)), '7 min');
    });

    test('a date that is past or under a minute away reads 0 min, a text that is no date reads as nothing', () {
      expect(getTimeDifference('2020-01-01 00:00:00'), '0 min');
      expect(getTimeDifference(endsIn()).isNotEmpty, isTrue);
      expect(getTimeDifference('soon'), '');
    });
  });

  group('Arabic, from the texts the app ships', () {
    setUp(() => speak('ar'));

    test('writes the units in Arabic with the numbers where they were', () {
      expect(getTimeDifference(endsIn(days: 30 * 14 + 1, hours: 1, minutes: 2)), '14 شهرًا 1 يوم');
      expect(getTimeDifference('2020-01-01 00:00:00'), '0 دقيقة');
    });

    test('a count of one is the plain text, a count of two the dual, three to ten the plural, eleven and more the singular again', () {
      expect(getTimeDifference(endsIn(minutes: 1)), '1 دقيقة');
      expect(getTimeDifference(endsIn(minutes: 2)), 'دقيقتان');
      expect(getTimeDifference(endsIn(minutes: 3)), '3 دقائق');
      expect(getTimeDifference(endsIn(minutes: 10)), '10 دقائق');
      expect(getTimeDifference(endsIn(minutes: 11)), '11 دقيقة');
      expect(getTimeDifference(endsIn(hours: 2)), 'ساعتان');
      expect(getTimeDifference(endsIn(hours: 5)), '5 ساعات');
      expect(getTimeDifference(endsIn(days: 3)), '3 أيام');
      expect(getTimeDifference(endsIn(days: 12)), '12 يومًا');
      expect(getTimeDifference(endsIn(days: 60)), 'شهران');
      expect(getTimeDifference(endsIn(days: 30 * 5)), '5 أشهر');
    });

    test('two units are each in the form of their own count', () {
      expect(getTimeDifference(endsIn(hours: 5, minutes: 7)), '5 ساعات 7 دقائق');
      expect(getTimeDifference(endsIn(days: 3, hours: 2)), '3 أيام ساعتان');
      expect(getTimeDifference(endsIn(days: 30 * 2 + 2, hours: 1)), 'شهران يومان');
    });

    test('the wrong "5 ساعة 7 دقيقة" is in no case', () {
      for (var h = 0; h <= 23; h++) {
        for (final m in [0, 1, 2, 3, 7, 10, 11, 25, 59]) {
          if (h == 0 && m == 0) continue;
          final text = getTimeDifference(endsIn(hours: h, minutes: m));
          for (final bad in [RegExp(r'(^| )([3-9]|10) (ساعة|دقيقة)'), RegExp(r'(^| )2 (ساعة|دقيقة)')]) {
            expect(bad.hasMatch(text), isFalse, reason: '$h h $m min: "$text"');
          }
        }
      }
    });

    test('every form the app asks for is a text the server has in Arabic', () {
      final ar = translationsOf('ar');
      for (final key in [
        for (final unit in ['mo', 'd', 'h', 'min']) for (final form in ['', ' few', ' many']) '{count} $unit$form',
        'two months', 'two days', 'two hours', 'two minutes',
      ]) {
        expect(ar[key], isNotNull, reason: key);
        expect(ar[key].toString().trim(), isNotEmpty, reason: key);
      }
    });
  });

  group('a language that has no text for a form', () {
    test('writes the plain text for it, never the name of the key', () async {
      await HiveManager().saveData(KeysManager.USER_BOX, KeysManager.LANG_CODE_KEY, 'ar');
      Localization.load(const Locale('ar'), translations: Translations({'{count} h': '{count} ساعة'}));
      expect(getTimeDifference(endsIn(hours: 5)), '5 ساعة');
      expect(getTimeDifference(endsIn(hours: 2)), '2 ساعة');
    });
  });
}
