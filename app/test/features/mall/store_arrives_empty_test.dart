// Owner 2026-11-05: the store arrives empty (the admin adds the products). Every tab of the store and of the bag then shows the kit's empty
// state: no product tile, no Send / Purchase button, no person icon, no exception. Pictures: store_shots_test (store_empty, bag_empty).
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall_strings.dart';
import 'package:general/src/features/mall/mall.dart';

import 'support/store_screens.dart';

void main() {
  setUpAll(() async {
    await openStoreHive();
    await Hive.openBox(KeysManager.Last_Time_Cache_Box);
  });

  for (final type in [4, 5, 6, 7, 12, 25, 28]) {
    test('the store answers an empty list for kind $type with the empty state, not an error', () async {
      await registerStoreScreens(StoreFakes(empty: true));
      final bloc = di<MallBloc>();
      bloc.add(GetMallTabEvent(wareType: type));
      await bloc.stream.firstWhere((s) => s.tab(type).request != RequestState.loading);
      expect(bloc.state.tab(type).items, isEmpty);
      expect(bloc.state.tab(type).request, RequestState.empty);
      await di.reset();
    });
  }

  for (final page in {'store': () => const MallPage(), 'bag': () => const BagPage()}.entries) {
    testWidgets('the ${page.key} with no product shows the empty state and nothing to buy, send or use', (t) async {
      await registerStoreScreens(StoreFakes(empty: true));
      addTearDown(() async => di.reset());
      await t.pumpWidget(ScreenUtilInit(designSize: const Size(400, 900), builder: (_, __) => MaterialApp(home: page.value())));
      await settleStore(t);

      expect(t.takeException(), isNull);
      expect(find.byType(AppEmptyState), findsWidgets, reason: 'the kit empty state');
      if (page.key == 'store') {
        expect(find.text(MallStrings.subEmptyStore.tr()), findsWidgets, reason: 'the store says nothing is on sale');
        expect(find.textContaining('Add '), findsNothing, reason: 'not the bag sentence');
      }
      expect(find.byType(MallProductItem), findsNothing);
      expect(find.byType(BagProductItem), findsNothing);
      expect(find.widgetWithText(ElevatedButton, StringManager.send.tr()), findsNothing, reason: 'no Send');
      for (final icon in [Icons.person, Icons.person_outline, Icons.person_outlined, Icons.account_circle, Icons.face]) {
        expect(find.byIcon(icon), findsNothing, reason: 'no person icon');
      }
    });
  }
}
