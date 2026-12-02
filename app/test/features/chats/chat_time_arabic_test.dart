import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/common/relative_time.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  late Directory tmp;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    tmp = await Directory.systemTemp.createTemp('hana_chat_time_ar');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<void> speak(String code) => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, code);

  test('in Arabic the clock is Arabic: ص or م after the time, no AM or PM', () async {
    await speak('ar');
    final morning = ChatTime.label('2026-11-02 10:46:00');
    final evening = ChatTime.label('2026-11-02 22:46:00');
    expect(morning, contains('ص'));
    expect(evening, contains('م'));
    for (final s in [morning, evening]) {
      expect(s, isNot(contains('AM')));
      expect(s, isNot(contains('PM')));
      expect(RegExp('[A-Za-z]').hasMatch(s), isFalse, reason: s);
    }
  });

  test('in English the same stamp is the English clock', () async {
    await speak('en');
    expect(ChatTime.label('2026-11-02 10:46:00'), '10:46 AM');
  });
}
