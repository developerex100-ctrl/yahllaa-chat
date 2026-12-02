// Owner 2026-11-08: the empty state has no refresh button any more; a tab with nothing in it refreshes by pulling down. The store page hands its
// reload to the kit (AppAsyncView.onRefresh), and the pull must ask the server for the tab again.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

import 'support/store_screens.dart';

void main() {
  setUpAll(() async {
    await openStoreHive();
    await Hive.openBox(KeysManager.Last_Time_Cache_Box);
  });

  testWidgets('pulling down on an empty store tab asks the server for the tab again', (t) async {
    final fakes = StoreFakes(empty: true);
    await registerStoreScreens(fakes);
    addTearDown(() async => di.reset());
    await t.pumpWidget(ScreenUtilInit(designSize: const Size(400, 900), builder: (_, __) => const MaterialApp(home: MallPage())));
    await settleStore(t);
    expect(find.byType(AppEmptyState), findsWidgets);
    final before = fakes.fetchMallCalls;

    await t.fling(find.byType(AppEmptyState).first, const Offset(0, 400), 1000);
    await settleStore(t);

    expect(fakes.fetchMallCalls, greaterThan(before), reason: 'the pull reloaded the tab');
  });
}
