// A kind that fills its tab from its own feature (StoreKind.loadExtra) and cannot load must not leave the tab on the spinner for ever, and must not
// pass for an empty tab (the owner's complaint was exactly an empty tab): the tab says it failed, with "retry", and pulling down loads it again.
// The contract between the two features is on StoreKind.loadExtra: a failure THROWS.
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

  Future<void> openTheKindTab(WidgetTester t) async {
    await registerStoreScreens(StoreFakes(empty: true));
    addTearDown(() async => di.reset());
    final last = StoreShelf.shown.indexWhere((s) => s.wareType == 77);
    await t.pumpWidget(ScreenUtilInit(designSize: const Size(400, 900), builder: (_, __) => MaterialApp(home: MallPage(index: last))));
    await settleStore(t);
  }

  testWidgets('a kind that cannot load its items shows an error with retry: not the spinner, not the empty state', (t) async {
    StoreKinds.register(_FlakyKind(failures: 1000));

    await openTheKindTab(t);

    expect(find.byType(AppLoading), findsNothing, reason: 'not the spinner for ever');
    expect(find.text('Nothing here'), findsNothing, reason: 'a failure is not "nothing here"');
    expect(find.byType(AppErrorView), findsOneWidget);
    expect(find.descendant(of: find.byType(AppErrorView), matching: find.byType(AppButton)), findsOneWidget, reason: 'the retry button');
  });

  testWidgets('pulling down after the failure loads the items again', (t) async {
    final kind = _FlakyKind(failures: 1);
    StoreKinds.register(kind);
    await openTheKindTab(t);
    expect(find.byType(AppErrorView), findsOneWidget, reason: 'control: the first load failed');

    await t.fling(find.byType(AppErrorView), const Offset(0, 400), 1000);
    await settleStore(t);

    expect(kind.calls, 2);
    expect(find.text('item one'), findsOneWidget);
    expect(find.byType(AppErrorView), findsNothing);
  });

  test('a NetworkExceptions thrown by loadExtra is the message of the failed tab', () async {
    StoreKinds.register(_FlakyKind(failures: 1, error: const BadRequest('numbers are closed')));
    final bloc = MallBloc(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: StoreFakes(empty: true)));

    bloc.add(const GetMallTabEvent(wareType: 77));
    await bloc.stream.firstWhere((s) => s.tab(77).request != RequestState.loading);

    expect(bloc.state.tab(77).request, RequestState.error);
    expect(bloc.state.tab(77).message, NetworkExceptions.getErrorMessage(const BadRequest('numbers are closed')));
    await bloc.close();
  });
}

class _FlakyKind extends StoreKind {
  _FlakyKind({required this.failures, this.error});
  int failures;
  final Object? error;
  int calls = 0;

  @override
  int get wareType => 77;
  @override
  String get label => 'Own items';
  @override
  String get emptyTitle => 'Nothing here';
  @override
  String get emptySub => 'Nothing here yet';

  @override
  Future<Object?> loadExtra() async {
    calls++;
    if (failures > 0) {
      failures--;
      throw error ?? StateError('the feature that owns this kind is not ready');
    }
    return const ['item one'];
  }

  @override
  List<MallEntity> visibleItems(List<MallEntity> items, Object? extra, int? picked) =>
      [for (final n in (extra as List<String>? ?? const <String>[])) MallModel(id: n, name: n, price: 5, imageType: 'png')];

  @override
  Widget? buildTab(BuildContext context, StoreKindTab tab) => ListView(
        children: [for (final n in (tab.state.extras[wareType] as List<String>? ?? const <String>[])) Text(n)],
      );
}
