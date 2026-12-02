// The bag's tabs are the store's tabs: one bar widget (the kit's AppTabBar, same text size, same scrolling), and the same kinds in the same
// order from one source (StoreShelf.shown). The owner saw two systems: a big header bar in the bag and a small bar with a divider in the store, and
// the special ID in a different place (last in the bag, before the profile frame in the store).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_config.dart';
import 'package:general/src/features/mall/bag_entries.dart';
import 'package:general/src/features/mall/bag_sections.dart';
import 'package:general/src/features/mall/mall.dart';

import '../../core/ui/conversation_kit_helpers.dart';
import 'support/store_screens.dart';

class _IdKind extends StoreKind {
  @override
  int get wareType => 60;
  @override
  String get label => 'Special Id';
  @override
  String get emptyTitle => 't';
  @override
  String get emptySub => 's';
}

void main() {
  late Directory tmp;
  setUpAll(() async => tmp = await openStoreHive());
  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });
  tearDown(() async {
    storeTypeRows = const [];
    StoreKinds.clearForTest();
    await di.reset();
  });

  const section = BagSectionSpec(slug: 'special_id', title: 'Special IDs', order: 60, wareType: 60);

  List<int?> bagOrder(List<BagEntry> e) => [for (final x in e) x.tab?.wareType ?? x.section!.wareType];

  test('the bag lists the kinds in the store order, the special ID where the store puts it', () {
    StoreKinds.register(_IdKind());
    storeTypeRows = storeTypesFromJson([
      {'type': 4, 'order': 1, 'enabled': true},
      {'type': 5, 'order': 2, 'enabled': true},
      {'type': 6, 'order': 3, 'enabled': true},
      {'type': 12, 'order': 4, 'enabled': true},
      {'type': 60, 'order': 5, 'enabled': true},
      {'type': 28, 'order': 6, 'enabled': true},
    ]);
    final store = [for (final s in StoreShelf.shown) s.wareType];
    expect(store, [4, 5, 6, 12, 60, 28]);
    expect(bagOrder(bagEntries(StoreTab.shownInBag({}), [section])), store);
  });

  test('a kind the owner stopped in the store has no bag tab unless it is a built-in one the user still owns', () {
    StoreKinds.register(_IdKind());
    storeTypeRows = storeTypesFromJson([
      {'type': 60, 'order': 1, 'enabled': false},
    ]);
    expect(bagOrder(bagEntries(StoreTab.shownInBag({}), [section])), isNot(contains(60)));
  });

  test('a section that names no kind goes after every tab', () {
    final entries = bagEntries(StoreTab.shownInBag({}), [const BagSectionSpec(slug: 'x', title: 'X', order: 1)]);
    expect(entries.last.section?.slug, 'x');
  });

  Future<TabBar> barOf(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(kitHost(page, scaffold: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AppHeaderTabBar), findsNothing, reason: 'the page uses the other tab system');
    return tester.widget<TabBar>(find.descendant(of: find.byType(AppTabBar), matching: find.byType(TabBar)));
  }

  testWidgets('the bag and the store draw the same bar: same text size, same scrolling, same line', (tester) async {
    final controller = TabController(length: 2, vsync: const TestVSync());
    addTearDown(controller.dispose);
    final bag = await barOf(tester, BagTabBar(controller: controller, entries: [for (final t in StoreTab.values.take(2)) BagEntry.tab(t)]));
    final bagSize = bag.labelStyle!.fontSize;
    await tester.pumpWidget(const SizedBox());
    await registerStoreScreens(StoreFakes());
    final store = await barOf(tester, const MallPage());
    expect(bag.isScrollable, store.isScrollable);
    expect(bagSize, store.labelStyle!.fontSize);
    expect(bag.dividerHeight, store.dividerHeight);
    expect(bag.indicatorSize, store.indicatorSize);
  });
}
