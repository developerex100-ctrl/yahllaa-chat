import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/language/language_catalog.dart';
import 'package:general/src/features/chats/common/relative_time.dart';
import 'package:intl/date_symbol_data_local.dart';

/// A right-to-left language whose am/pm is Latin (Hebrew `PM`) drew the clock reversed (`PM 10:46`). The clock is wrapped in a
/// left-to-right isolate there; Arabic (`م`, no Latin letter) and English are left exactly as they are.
void main() {
  late Directory tmp;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await initializeDateFormatting('he');
    tmp = await Directory.systemTemp.createTemp('hana_chat_time_rtl');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    LanguageCatalog.setForTest(const [
      AppLanguageInfo(code: 'en', nativeName: 'English', isRtl: false),
      AppLanguageInfo(code: 'ar', nativeName: 'العربية', isRtl: true),
      AppLanguageInfo(code: 'he', nativeName: 'עברית', isRtl: true),
    ]);
  });

  tearDownAll(() async {
    LanguageCatalog.setForTest(null);
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<void> speak(String code) => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, code);

  test('Hebrew: the Latin am/pm clock is isolated so it reads 10:46 PM, not PM 10:46', () async {
    await speak('he');
    final label = ChatTime.label('2026-11-02 22:46:00');
    expect(label, '⁦10:46 PM⁩');
    expect(RelativeTime.clock(DateTime(2026, 11, 2, 22, 46)), label);
  });

  test('Arabic and English clocks carry no isolate', () async {
    await speak('ar');
    expect(ChatTime.label('2026-11-02 22:46:00'), '10:46 م');
    await speak('en');
    expect(ChatTime.label('2026-11-02 22:46:00'), '10:46 PM');
  });

  testWidgets('the isolated clock draws the digits first in a right-to-left row (the plain one draws PM first)', (tester) async {
    await tester.runAsync(() => speak('he'));
    final isolated = ChatTime.label('2026-11-02 22:46:00');
    Future<double> gap(String text) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Align(alignment: Alignment.topRight, child: Text(text, key: const ValueKey('clock'))),
          ),
        ),
      ));
      final box = tester.renderObject<RenderParagraph>(find.byKey(const ValueKey('clock')));
      final digits = text.indexOf('10');
      final boxes = box.getBoxesForSelection(TextSelection(baseOffset: digits, extentOffset: digits + 5));
      final pm = box.getBoxesForSelection(TextSelection(baseOffset: text.indexOf('PM'), extentOffset: text.indexOf('PM') + 2));
      // positive when the digits sit left of the letters (reads digits then PM when left to right)
      return pm.first.left - boxes.first.left;
    }

    expect(await gap(isolated), greaterThan(0));
    expect(await gap('10:46 PM'), lessThan(0));
  });
}
