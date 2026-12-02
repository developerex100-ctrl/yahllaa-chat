// The length a ware lasts ("7 days" on a card of the store, "The duration starts at the first wear - 30 days" under a card of the bag) is written
// with the form its count takes in the language of the app: Arabic says "يومان", "7 أيام", "30 يومًا", not "7 يوم" and "30 يوم" for every count.
import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_time_left.dart';
import 'package:general/src/features/mall/mall.dart';

import '../../core/ui/conversation_kit_helpers.dart';
import '../../support/translation_files.dart';
import 'support/store_screens.dart';

void main() {
  late Directory tmp;
  setUpAll(() async => tmp = await openStoreHive());
  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });
  tearDown(() async => di.reset());

  Future<void> speak(String code) async {
    await HiveManager().saveData(KeysManager.USER_BOX, KeysManager.LANG_CODE_KEY, code);
    Localization.load(Locale(code), translations: Translations(code == 'en' ? const {} : {for (final e in translationsOf(code).entries) e.key: e.value.toString()}));
  }

  test('English writes the count and the word, as before', () async {
    await speak('en');
    expect(daysOfAWare(7), '7 days');
    expect(daysOfAWare(30), '30 days');
    expect(daysOfAWare(2), '2 days');
  });

  test('Arabic gives a count of one the plain text, two the dual, three to ten the plural, eleven and more the singular again', () async {
    await speak('ar');
    expect(daysOfAWare(1), '1 يوم');
    expect(daysOfAWare(2), 'يومان');
    expect(daysOfAWare(3), '3 أيام');
    expect(daysOfAWare(7), '7 أيام');
    expect(daysOfAWare(10), '10 أيام');
    expect(daysOfAWare(11), '11 يومًا');
    expect(daysOfAWare(30), '30 يومًا');
    expect(daysOfAWare(90), '90 يومًا');
  });

  testWidgets('the Arabic store card says "7 أيام" and "30 يومًا"', (tester) async {
    await tester.runAsync(() => speak('ar'));
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await registerStoreScreens(StoreFakes(arabic: true));
    await tester.pumpWidget(kitHost(const MallPage(), scaffold: false, dir: TextDirection.rtl));
    await settleStore(tester);
    expect(find.text('7 أيام'), findsWidgets);
    expect(find.text('30 يومًا'), findsWidgets);
    expect(find.text('90 يومًا'), findsWidgets);
    expect(find.text('7 يوم'), findsNothing);
    expect(find.text('30 يوم'), findsNothing);
  });

  testWidgets('the Arabic bag card says the first-wear line with the plural form of its days', (tester) async {
    await tester.runAsync(() => speak('ar'));
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await registerStoreScreens(StoreFakes(arabic: true));
    await tester.pumpWidget(kitHost(const BagPage(), scaffold: false, dir: TextDirection.rtl));
    await settleStore(tester);
    expect(find.textContaining('7 أيام'), findsWidgets);
    expect(find.textContaining('30 يومًا'), findsWidgets);
    // the worn card's time left runs to a fixed date, so it reads "27 يومًا" some months: only the first-wear line is asked about the wrong singular
    expect(find.textContaining(' - 7 يوم'), findsNothing);
    expect(find.textContaining(' - 30 يوم '), findsNothing);
  });
}
