// the store and the bag tabs follow the
// panel's store-types list (app-check `mall_types`): its order, and a stopped
// kind is gone. Without the list the built-in order stays.
import 'package:general/src/features/mall/bag_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/auth/data/model/config_model.dart';
import 'package:general/src/features/mall/mall.dart';

List<int> shownTypes() => [for (final t in StoreShelf.shown) t.wareType];

/// A feature's kind of ware (ware type 25) registered in the store.
class _FeatureKind extends StoreKind {
  @override
  int get wareType => 25;
  @override
  String get label => 'k';
  @override
  String get emptyTitle => 't';
  @override
  String get emptySub => 's';
}


void main() {
  bagTests();
  tieTests();
  setUp(() => StoreKinds.register(_FeatureKind()));
  tearDown(() {
    storeTypeRows = const [];
    StoreKinds.clearForTest();
  });

  test('no list from the server keeps the built-in order', () {
    storeTypeRows = const [];
    expect(StoreTab.shown, StoreTab.values);
  });

  test('the panel order wins and a stopped kind disappears', () {
    // the owner's panel: entrance, profile frame, bubble, wabble first.
    storeTypeRows = storeTypesFromJson([
      {'type': 6, 'order': 1, 'enabled': true},
      {'type': 28, 'order': 2, 'enabled': true},
      {'type': 5, 'order': 3, 'enabled': true},
      {'type': 12, 'order': 4, 'enabled': true},
      {'type': 4, 'order': 5, 'enabled': false},
      {'type': 7, 'order': 6, 'enabled': true},
      {'type': 25, 'order': 7, 'enabled': true},
    ]);
    // 7 (the Mic Wave) left the store and the bag with the rooms (b94572239): a panel that still lists it changes nothing
    expect(shownTypes(), [6, 28, 5, 12, 25]);
  });

  test('a kind the server does not list is open and goes last', () {
    storeTypeRows = storeTypesFromJson([
      {'type': 12, 'order': 1, 'enabled': true},
      {'type': 999, 'order': 2, 'enabled': true},
    ]);
    expect(shownTypes().first, 12);
    expect(shownTypes().length, StoreTab.values.length + 1);
    expect(
      shownTypes().toSet(),
      {...StoreTab.values.map((t) => t.wareType), 25},
    );
  });

  test('every kind stopped keeps the full list, never an empty tab bar', () {
    storeTypeRows = storeTypesFromJson([
      for (final t in StoreTab.values)
        {'type': t.wareType, 'order': 1, 'enabled': false},
    ]);
    expect(StoreTab.shown, StoreTab.values);
  });

  test('storeTypesFromJson drops bad rows and reads string flags', () {
    final rows = storeTypesFromJson([
      {'type': '6', 'order': '2', 'enabled': 0},
      'junk',
      {'order': 1},
    ]);
    expect(rows, [(type: 6, order: 2, enabled: false)]);
    expect(storeTypesFromJson(null), isEmpty);
    expect(storeTypesFromJson({'a': 1}), isEmpty);
  });
}

// owner decision on #739: a stopped kind leaves the bag too, unless the user
// still owns items of it.
void bagTests() {
  group('bag tabs', () {
    tearDown(() => storeTypeRows = const []);
    final rows = [
      {'type': 6, 'order': 1, 'enabled': true},
      {'type': 4, 'order': 2, 'enabled': false},
      {'type': 5, 'order': 3, 'enabled': true},
    ];

    test('a stopped kind with nothing owned is gone from the bag', () {
      storeTypeRows = storeTypesFromJson(rows);
      final tabs = StoreTab.shownInBag({});
      expect(tabs.map((t) => t.wareType).take(2), [6, 5]);
      expect(tabs.contains(StoreTab.frame), isFalse);
      expect(StoreTab.stopped, [StoreTab.frame]);
    });

    test(
      'a stopped kind the user still owns keeps its tab, in panel order',
      () {
        storeTypeRows = storeTypesFromJson(rows);
        final tabs = StoreTab.shownInBag({StoreTab.frame});
        expect(tabs.map((t) => t.wareType).take(3), [6, 4, 5]);
        expect(
          StoreTab.shown.contains(StoreTab.frame),
          isFalse,
          reason: 'the store itself still hides it',
        );
      },
    );
  });
}

void tieTests() {
  test('equal order keeps the server position', () {
    storeTypeRows = storeTypesFromJson([
      for (final t in [12, 6, 5, 4, 28, 25, 7])
        {'type': t, 'order': 1, 'enabled': true},
    ]);
    expect(shownTypes(), [12, 6, 5, 4, 28, 25], reason: '7 is listed by the server and is not a kind of the store any more');
    storeTypeRows = const [];
  });
}
