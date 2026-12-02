import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'package:general/src/features/mall/presentation/store_tabs.dart';
import 'package:general/src/features/mall/store_kinds.dart';

/// Owner decision 11-03: the special ID is a feature of its own. The store sells it only as a registered kind (StoreKinds) and the bag
/// lists it as a mall.bag_section; no file of the store may name it.
void main() {
  test('no file of the store names the special id', () {
    final name = RegExp(r'special[ _-]?id', caseSensitive: false);
    final hits = <String>[];
    for (final f in Directory('lib/src/features/mall').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') && !f.path.endsWith('.json') && !f.path.endsWith('.yaml')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (name.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('the built-in tabs and the types have no special id; a registered kind is a shelf of its own', () {
    expect(MallOrBagType.values.map((e) => e.name), isNot(contains('specialId')));
    expect(StoreTab.values.map((e) => e.name), isNot(contains('specialId')));
    expect(StoreTab.byWareType(25), isNull);
    StoreKinds.clearForTest();
    StoreKinds.register(_Kind());
    addTearDown(StoreKinds.clearForTest);
    final shelf = StoreShelf.shown.firstWhere((s) => s.wareType == 25);
    expect(shelf.type, MallOrBagType.kind);
    expect(shelf.tab, isNull);
    expect(shelf.label, 'k');
    expect(StoreTab.shown.any((t) => t.wareType == 25), isFalse);
  });
}

class _Kind extends StoreKind {
  @override
  int get wareType => 25;
  @override
  String get label => 'k';
  @override
  String get emptyTitle => 't';
  @override
  String get emptySub => 's';
}
