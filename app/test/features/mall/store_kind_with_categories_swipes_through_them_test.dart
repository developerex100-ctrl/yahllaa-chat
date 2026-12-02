// Owner 2026-11-09 (v24, on his phone): in a store tab that has a strip of categories, a sideways swipe went to the next KIND instead of the next
// category. It must page through the categories first, and only past the last one go on to the next kind (past the first one: the kind before),
// the same way in Arabic (RTL) and in English. A kind entered by a swipe starts at its first category, or at its last when the swipe came back.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_strings.dart';
import 'package:general/src/features/mall/presentation/mall/view/widgets/store_pick_pages.dart';
import 'package:general/src/features/mall/presentation/store_tabs.dart';

import 'support/store_screens.dart';

/// A kind after the one with categories, with nothing to pick from: the "next kind" of the swipe.
class _Plain extends StoreKind {
  const _Plain();
  @override
  int get wareType => 99;
  @override
  String get label => 'Plain kind';
  @override
  String get emptyTitle => 'Nothing here';
  @override
  String get emptySub => 'Nothing here yet';
}

/// A kind with [count] categories, written against the store's own API only (no feature): it names its picks and builds its tab from `tab.pages`.
class _Cats extends StoreKind {
  const _Cats(this.count, {this.type = 88});
  final int count;
  final int type;

  @override
  int get wareType => type;
  @override
  String get label => type == 88 ? 'Cats' : 'Cats $type';
  @override
  String get emptyTitle => 'Nothing here';
  @override
  String get emptySub => 'Nothing here yet';

  @override
  Future<Object?> loadExtra() async => count;

  @override
  List<int> pickIds(Object? extra) => [for (var c = 1; c <= (extra as int? ?? 0); c++) c];

  @override
  int? effectivePick(List<MallEntity> items, Object? extra, int? picked) {
    final ids = pickIds(extra);
    return ids.contains(picked) ? picked : ids.firstOrNull;
  }

  @override
  List<MallEntity> visibleItems(List<MallEntity> items, Object? extra, int? picked) {
    final id = effectivePick(items, extra, picked);
    return id == null ? const [] : [for (var n = 1; n <= 2; n++) MallModel(id: '$id$n', name: 'w$id$n', price: 10, imageType: 'png')];
  }

  @override
  StoreKindCell? cell(BuildContext context, MallEntity item, {required VoidCallback preview}) =>
      StoreKindCell(topLine: '', center: Text(item.name ?? ''));

  @override
  Widget? buildTab(BuildContext context, StoreKindTab tab) {
    final extra = tab.state.extras[wareType];
    return tab.pages(
      ids: pickIds(extra),
      selected: effectivePick(const [], extra, tab.state.picks[wareType]),
      onSelect: (id) => tab.bloc.add(SelectKindPickEvent(wareType: wareType, pick: id)),
      page: (id) => tab.grid(
        gridKey: ValueKey('cat_$id'),
        items: visibleItems(const [], extra, id),
        isLoading: false,
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await openStoreHive();
    await Hive.openBox(KeysManager.Last_Time_Cache_Box);
  });
  tearDown(StoreKinds.clearForTest);

  late int withCategories;
  late int after;

  Future<MallBloc> open(WidgetTester t, {int categories = 3, int? at, TextDirection direction = TextDirection.ltr}) async {
    StoreKinds.register(_Cats(categories));
    StoreKinds.register(const _Plain());
    await registerStoreScreens(StoreFakes(empty: true));
    addTearDown(() async => di.reset());
    withCategories = StoreShelf.shown.indexWhere((s) => s.wareType == 88);
    after = StoreShelf.shown.indexWhere((s) => s.wareType == 99);
    expect(after, withCategories + 1, reason: 'the plain kind comes right after the kind with categories');
    await t.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() async {
      await t.pumpWidget(const SizedBox());
      await t.binding.setSurfaceSize(null);
    });
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => MaterialApp(
        builder: (_, child) => Directionality(textDirection: direction, child: child!),
        home: MallPage(index: at ?? withCategories),
      ),
    ));
    await settleStore(t);
    await settleStore(t);
    return di<MallBloc>();
  }

  int tabOf(MallBloc bloc) => bloc.state.tabBarIndex;
  int? pickOf(MallBloc bloc) => StoreKinds.of(88)!.effectivePick(const [], bloc.state.extras[88], bloc.state.picks[88]);

  Future<void> swipe(WidgetTester t, Finder on, {required bool toNext, required TextDirection direction}) async {
    // The next page is on the left in English and on the right in Arabic.
    final left = (direction == TextDirection.ltr) == toNext;
    await t.drag(on, Offset(left ? -300 : 300, 0));
    await settleStore(t);
    await settleStore(t);
  }

  for (final direction in TextDirection.values) {
    final name = direction == TextDirection.rtl ? 'Arabic (RTL)' : 'English (LTR)';

    testWidgets('$name: a swipe pages through the 3 categories, and past the last one goes on to the next kind', (t) async {
      final bloc = await open(t, direction: direction);
      expect(pickOf(bloc), 1);

      await swipe(t, find.byType(StorePickPages), toNext: true, direction: direction);
      expect(pickOf(bloc), 2, reason: 'first swipe: the second category, still the same kind');
      expect(tabOf(bloc), withCategories);

      await swipe(t, find.byType(StorePickPages), toNext: true, direction: direction);
      expect(pickOf(bloc), 3);
      expect(tabOf(bloc), withCategories);

      await swipe(t, find.byType(StorePickPages), toNext: true, direction: direction);
      expect(tabOf(bloc), after, reason: 'past the last category: the next kind');
    });

    testWidgets('$name: the other way, back through the categories, and before the first one to the kind before', (t) async {
      final bloc = await open(t, at: after, direction: direction);

      await swipe(t, find.byType(TabBarView), toNext: false, direction: direction);
      expect(tabOf(bloc), withCategories);
      expect(pickOf(bloc), 3, reason: 'came back from the kind after it: starts at its last category');

      await swipe(t, find.byType(StorePickPages), toNext: false, direction: direction);
      expect(pickOf(bloc), 2);
      await swipe(t, find.byType(StorePickPages), toNext: false, direction: direction);
      expect(pickOf(bloc), 1);
      expect(tabOf(bloc), withCategories);

      await swipe(t, find.byType(StorePickPages), toNext: false, direction: direction);
      expect(tabOf(bloc), withCategories - 1, reason: 'before the first category: the kind before');
    });
  }

  testWidgets('a kind entered from the kind before it starts at its first category, whatever it showed last time', (t) async {
    final bloc = await open(t);
    await swipe(t, find.byType(StorePickPages), toNext: true, direction: TextDirection.ltr);
    await swipe(t, find.byType(StorePickPages), toNext: true, direction: TextDirection.ltr);
    expect(pickOf(bloc), 3);

    await t.ensureVisible(find.text(MallStrings.wabble));
    await t.pump();
    await t.tap(find.text(MallStrings.wabble));
    await settleStore(t);
    await settleStore(t);
    expect(tabOf(bloc), withCategories - 1);

    await swipe(t, find.byType(TabBarView), toNext: true, direction: TextDirection.ltr);
    expect(tabOf(bloc), withCategories);
    expect(pickOf(bloc), 1, reason: 'entered going forward: the first category');
  });

  Future<void> tapKind(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label));
    await t.pump();
    await t.tap(find.text(label));
    await settleStore(t);
    await settleStore(t);
  }

  testWidgets('a tap on a kind name gives back the category the user had chosen, next kind or far kind', (t) async {
    final bloc = await open(t);
    await swipe(t, find.byType(StorePickPages), toNext: true, direction: TextDirection.ltr);
    expect(pickOf(bloc), 2);

    await tapKind(t, 'Plain kind'); // the kind right after
    expect(tabOf(bloc), after);
    await tapKind(t, 'Cats'); // back by a tap, not a swipe: it was the second category and it is
    expect(tabOf(bloc), withCategories);
    expect(pickOf(bloc), 2, reason: 'a tap is not a swipe: no first or last category is chosen for the user');

    await tapKind(t, MallStrings.wabble); // a kind before it, far from the end of the categories
    expect(tabOf(bloc), isNot(withCategories));
    await tapKind(t, 'Cats');
    expect(pickOf(bloc), 2);
  });

  testWidgets('the strip choosing a category moves the pages to it, in both directions', (t) async {
    final bloc = await open(t);
    expect(pickOf(bloc), 1);
    double left(int id) => t.getTopLeft(find.byKey(ValueKey('store_pick_page_$id'))).dx;

    bloc.add(SelectKindPickEvent(wareType: 88, pick: 3));
    await settleStore(t);
    await settleStore(t);
    expect(pickOf(bloc), 3);
    expect(left(3), closeTo(0, 1), reason: 'the third page is the one on the screen');

    bloc.add(SelectKindPickEvent(wareType: 88, pick: 2));
    await settleStore(t);
    await settleStore(t);
    expect(left(2), closeTo(0, 1));
    expect(pickOf(bloc), 2, reason: 'moving the pages by the strip does not pick the pages passed on the way');
  });

  testWidgets('one long drag past the first category moves to the kind before and no further', (t) async {
    final bloc = await open(t);
    expect(pickOf(bloc), 1);
    final centre = t.getCenter(find.byType(StorePickPages));

    final g = await t.startGesture(centre);
    for (var i = 0; i < 40; i++) {
      await g.moveBy(const Offset(20, 0)); // left to right: toward the kind before (LTR)
      await t.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await settleStore(t);
    await settleStore(t);

    expect(tabOf(bloc), withCategories - 1, reason: 'one swipe changes one kind, however long the finger stays down');
  });

  testWidgets('a swipe that hands over from the first category of a kind to a kind with categories lands on that kind\'s LAST one, and the other way on its first', (t) async {
    // Two kinds with categories side by side: the hand-over of an inner swipe (not a drag of the kinds' own pages) decides where the next kind starts.
    StoreKinds.register(const _Cats(3));
    StoreKinds.register(const _Cats(3, type: 89));
    await registerStoreScreens(StoreFakes(empty: true));
    addTearDown(() async => di.reset());
    final first = StoreShelf.shown.indexWhere((s) => s.wareType == 88);
    final second = StoreShelf.shown.indexWhere((s) => s.wareType == 89);
    expect(second, first + 1);
    await t.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() async {
      await t.pumpWidget(const SizedBox());
      await t.binding.setSurfaceSize(null);
    });
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => MaterialApp(home: MallPage(index: second)),
    ));
    await settleStore(t);
    await settleStore(t);
    final bloc = di<MallBloc>();
    int? pick(int type) => StoreKinds.of(type)!.effectivePick(const [], bloc.state.extras[type], bloc.state.picks[type]);
    expect(tabOf(bloc), second);
    expect(pick(89), 1);

    await swipe(t, find.byType(StorePickPages), toNext: false, direction: TextDirection.ltr);
    expect(tabOf(bloc), first, reason: 'before the first category of the second kind: the kind before');
    expect(pick(88), 3, reason: 'handed over going back: the last category of the kind it lands in');

    await swipe(t, find.byType(StorePickPages), toNext: true, direction: TextDirection.ltr);
    expect(tabOf(bloc), second, reason: 'past the last category of the first kind: the next kind');
    expect(pick(89), 1, reason: 'handed over going forward: its first category');
  });

  testWidgets('a swipe between kinds, a pick inside it, and then a tap on a kind name and back keep the pick', (t) async {
    final bloc = await open(t, at: after);
    await swipe(t, find.byType(TabBarView), toNext: false, direction: TextDirection.ltr);
    expect(tabOf(bloc), withCategories);
    expect(pickOf(bloc), 3, reason: 'the swipe came back from the kind after: the last category');
    await swipe(t, find.byType(StorePickPages), toNext: false, direction: TextDirection.ltr);
    expect(pickOf(bloc), 2);

    await tapKind(t, 'Plain kind');
    await tapKind(t, 'Cats');

    expect(tabOf(bloc), withCategories);
    expect(pickOf(bloc), 2, reason: 'the tap is not a swipe: neither the first nor the last category, the one the user had');
  });

  testWidgets('a kind with no categories still swipes between kinds', (t) async {
    final bloc = await open(t, at: 0);
    await swipe(t, find.byType(TabBarView), toNext: true, direction: TextDirection.ltr);
    expect(tabOf(bloc), 1);
    await swipe(t, find.byType(TabBarView), toNext: false, direction: TextDirection.ltr);
    expect(tabOf(bloc), 0);
  });
}
