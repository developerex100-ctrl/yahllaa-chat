// The scrolling tab bars of the bag and of the store start a kit gap in from the edge of the screen, on the side the language starts from, and both
// start at the same place: the bag's first tab used to touch the edge ("Bubbles" cut at x=0) while the store's sat 24 px in.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/bag_entries.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_sections.dart';
import 'package:general/src/features/mall/mall.dart';

import '../../core/ui/conversation_kit_helpers.dart';
import 'support/store_screens.dart';

void main() {
  late Directory tmp;
  setUpAll(() async => tmp = await openStoreHive());
  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });
  tearDown(() async => di.reset());

  const width = 375.0;

  /// How far in from the screen edge the language starts from the first tab's label begins.
  double inset(WidgetTester tester, TextDirection dir) {
    final first = find.descendant(of: find.byType(TabBar), matching: find.byType(Text)).first;
    return dir == TextDirection.ltr ? tester.getTopLeft(first).dx : width - tester.getTopRight(first).dx;
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(width, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<double> bag(WidgetTester tester, TextDirection dir) async {
    phone(tester);
    final controller = TabController(length: StoreTab.values.length, vsync: const TestVSync());
    addTearDown(controller.dispose);
    await tester.pumpWidget(kitHost(BagTabBar(controller: controller, entries: [for (final t in StoreTab.values) BagEntry.tab(t)]), dir: dir));
    await tester.pump();
    return inset(tester, dir);
  }

  Future<double> store(WidgetTester tester, TextDirection dir) async {
    phone(tester);
    await registerStoreScreens(StoreFakes());
    await tester.pumpWidget(kitHost(const MallPage(), scaffold: false, dir: dir));
    await settleStore(tester);
    return inset(tester, dir);
  }

  for (final dir in TextDirection.values) {
    testWidgets('the first tab of the bag starts a kit gap in from the edge (${dir.name})', (tester) async {
      expect(await bag(tester, dir), greaterThanOrEqualTo(AppSpace.lg), reason: 'the first tab of the bag touches the edge of the screen');
    });

    testWidgets('the first tab of the store starts a kit gap in from the edge (${dir.name})', (tester) async {
      expect(await store(tester, dir), greaterThanOrEqualTo(AppSpace.lg));
    });

    testWidgets('the bag and the store start their first tab at the same place (${dir.name})', (tester) async {
      final inBag = await bag(tester, dir);
      await tester.pumpWidget(const SizedBox());
      final inStore = await store(tester, dir);
      expect((inBag - inStore).abs(), lessThanOrEqualTo(2), reason: 'bag $inBag, store $inStore');
    });
  }
}
