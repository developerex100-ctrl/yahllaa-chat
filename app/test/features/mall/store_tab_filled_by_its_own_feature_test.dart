// Owner 2026-11-08: "I published 3 special ids and they did not show in the app". The list of the store for that kind is empty by design (its
// items come from the feature that owns the kind, StoreKind.loadExtra), and the tab used to take its state from that empty list: it showed the
// empty state while it had items. The store page judges the tab by what the kind shows, and the empty tab has no refresh button (pull down).
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/presentation/store_tabs.dart';

import 'support/store_screens.dart';

void main() {
  setUpAll(() async {
    await openStoreHive();
    await Hive.openBox(KeysManager.Last_Time_Cache_Box);
  });

  tearDown(StoreKinds.clearForTest);

  testWidgets('a tab whose items come from its own feature shows them, not the empty state, while the store list of that kind is empty', (t) async {
    StoreKinds.register(_KindWithItsOwnItems(const ['item one', 'item two', 'item three']));
    await registerStoreScreens(StoreFakes(empty: true));
    addTearDown(() async => di.reset());
    final last = StoreShelf.shown.indexWhere((s) => s.wareType == 77);
    expect(last, greaterThanOrEqualTo(0), reason: 'the kind is a tab of the store');

    await t.pumpWidget(ScreenUtilInit(designSize: const Size(400, 900), builder: (_, __) => MaterialApp(home: MallPage(index: last))));
    await settleStore(t);

    expect(t.takeException(), isNull);
    for (final text in ['item one', 'item two', 'item three']) {
      expect(find.text(text), findsOneWidget, reason: '$text is on the tab');
    }
    expect(find.byType(AppEmptyState), findsNothing, reason: 'a tab with items is not empty');
  });

  testWidgets('a really empty store tab has no refresh button: pulling down refreshes it', (t) async {
    await registerStoreScreens(StoreFakes(empty: true));
    addTearDown(() async => di.reset());

    await t.pumpWidget(ScreenUtilInit(designSize: const Size(400, 900), builder: (_, __) => const MaterialApp(home: MallPage())));
    await settleStore(t);

    expect(find.byType(AppEmptyState), findsWidgets);
    for (final button in [ElevatedButton, OutlinedButton, TextButton, AppButton]) {
      expect(find.descendant(of: find.byType(AppEmptyState), matching: find.byType(button)), findsNothing, reason: 'no refresh button on the empty store ($button)');
    }
  });
}

class _KindWithItsOwnItems extends StoreKind {
  _KindWithItsOwnItems(this.names);
  final List<String> names;

  @override
  int get wareType => 77;
  @override
  String get label => 'Own items';
  @override
  String get emptyTitle => 'Nothing here';
  @override
  String get emptySub => 'Nothing here yet';

  @override
  Future<Object?> loadExtra() async => names;

  @override
  List<MallEntity> visibleItems(List<MallEntity> items, Object? extra, int? picked) =>
      [for (final n in (extra as List<String>? ?? const <String>[])) MallModel(id: n, name: n, price: 5, imageType: 'png')];

  @override
  Widget? buildTab(BuildContext context, StoreKindTab tab) => ListView(
        children: [for (final n in (tab.state.extras[wareType] as List<String>? ?? const <String>[])) Text(n)],
      );
}
