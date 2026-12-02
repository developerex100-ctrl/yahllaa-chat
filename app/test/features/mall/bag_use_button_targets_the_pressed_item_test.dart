// The bag's Use / Un use button fell back to bagList[0] when the
// selection was not in the list, so "Un use" took off the wrong item (the
// server answered 200 and the worn item stayed on).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  final first = _bag(1);
  final worn = _bag(2, worn: true);
  final third = _bag(3);
  final list = [first, worn, third];

  test('empty selection acts on the worn item, not index 0', () {
    expect(BagTabBarView.targetOf(list, null)?.id, 2);
  });

  test('a selection that left the list acts on the worn item, not index 0', () {
    expect(BagTabBarView.targetOf(list, _bag(99))?.id, 2);
  });

  test('an explicit selection in the list wins over the worn item', () {
    expect(BagTabBarView.targetOf(list, third)?.id, 3);
  });

  test('the list copy of the selection is used (fresh isUsed)', () {
    expect(BagTabBarView.targetOf(list, _bag(2))?.isUsed, isTrue);
  });

  test('nothing selected and nothing worn: no target', () {
    expect(BagTabBarView.targetOf([first, third], null), isNull);
    expect(BagTabBarView.targetOf(const [], null), isNull);
  });

  test('the button no longer falls back to the first item', () {
    final src = File(
            'lib/src/features/mall/presentation/bag/view/components/bag_tab_bar_view.dart')
        .readAsStringSync();
    expect(src, isNot(contains('bagList[index].isUsed')));
    expect(src, isNot(contains('bagList[index].using')));
    expect(src, isNot(contains('== -1) ? 0')));
  });
}

MyBagEntity _bag(int id, {bool worn = false}) => MyBagEntity(
      id: id,
      name: 'a$id',
      isDress: worn ? 1 : 0,
      isUsed: worn,
      use: false,
    );
