// The bag's Send button showed on any item with using == 0; POST send_pack only moves a pack that is unused AND unstarted
// (is_used 0, using 0, expire NULL) and answers 404 to a worn-then-taken-off one. The resource writes expire as a date once the clock
// started and as the day count before it (Pack::getFormattedExpireAttribute).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/data/model/my_bag_model.dart';
import 'package:general/src/features/mall/mall.dart';

MyBagEntity _bag({bool used = false, int using = 0, String? expire = '30', bool? sendable}) =>
    MyBagEntity(id: 1, isUsed: used, using: using, expire: expire, sendable: sendable, use: false);

void main() {
  test('an unopened pack (days in expire) can be sent', () {
    expect(_bag(expire: '30').canBeSent, isTrue);
    expect(_bag(expire: '').canBeSent, isTrue);
    expect(_bag(expire: null).canBeSent, isTrue);
  });

  test('a worn pack cannot', () {
    expect(_bag(used: true, using: 1, expire: '2026-12-01 10:00:00').canBeSent, isFalse);
    expect(_bag(using: 1).canBeSent, isFalse);
  });

  test('a pack worn once and taken off (clock started, a date in expire) cannot', () {
    expect(_bag(expire: '2026-12-01 10:00:00').canBeSent, isFalse);
  });

  test('is_used alone refuses, as the server does', () {
    expect(_bag(used: true).canBeSent, isFalse);
  });

  group('the server answers (`sendable`), the fields are only the fallback', () {
    test('the answer wins over the fields', () {
      expect(_bag(expire: '30', sendable: false).canBeSent, isFalse);
      expect(_bag(expire: '2026-12-01 10:00:00', sendable: true).canBeSent, isTrue);
    });

    test('a pack put on here is not sendable even before the list is read again', () {
      expect(_bag(used: true, using: 1, sendable: true).canBeSent, isFalse);
      expect(_bag(sendable: true).copyWith(isUsed: true, using: 1).canBeSent, isFalse);
    });

    test('copyWith keeps `using` and `sendable`', () {
      final c = _bag(using: 1, sendable: false).copyWith(use: true);
      expect(c.using, 1);
      expect(c.sendable, isFalse);
    });

    Map<String, dynamic> row(Map<String, dynamic> over) =>
        {'id': 1, 'is_used': false, 'using': 0, 'expire': '30', ...over};

    test('my_pack JSON: a bool is read, a missing or odd value is null (old server)', () {
      expect(MyBagModel.fromJson(row({'sendable': true})).sendable, isTrue);
      expect(MyBagModel.fromJson(row({'sendable': false})).sendable, isFalse);
      expect(MyBagModel.fromJson(row({})).sendable, isNull);
      expect(MyBagModel.fromJson(row({'sendable': 'yes'})).sendable, isNull);
    });

    test('an old server (no key) falls back to the fields', () {
      expect(MyBagModel.fromJson(row({'expire': '2026-12-01 10:00:00'})).canBeSent, isFalse);
      expect(MyBagModel.fromJson(row({})).canBeSent, isTrue);
    });
  });

  test('the Send button is behind the gate, not behind using alone', () {
    final src = File('lib/src/features/mall/presentation/bag/view/components/bag_tab_bar_view.dart').readAsStringSync();
    expect(src, contains('item.canBeSent'));
    expect(src, isNot(contains('item.using == 0')));
  });
}
