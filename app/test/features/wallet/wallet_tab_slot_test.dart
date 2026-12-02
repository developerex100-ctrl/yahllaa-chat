import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/presentation/view/components/wallet_tabs.dart';

/// The wallet screen draws the tabs features register in the wallet.tab place after its
/// own (coins, diamonds) and names none of them. Before this the agency's
/// "profits" could only be a separate button in the profile menu.
void main() {
  tearDown(() {
    Places.clearPlace('wallet.tab');
    AppFeatures.reset();
  });

  PlaceEntry tab(String id, int order,
          {bool Function(BuildContext)? visible, String? feature}) =>
      PlaceEntry(
        id: id,
        order: order,
        feature: feature,
        data: {
          'titleKey': 'title_$id',
          'builder': (BuildContext _) => Text('body_$id'),
          if (visible != null) 'visible': visible,
        },
      );

  /// Draws the wallet's extra labels + bodies exactly as CoinsTabBar /
  /// CoinsTabBarView do, over a real TabController.
  Widget host() => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Builder(builder: (context) {
              final extras = WalletTabs.extras(context);
              if (extras.isEmpty) {
                return const Text('only-base');
              }
              return DefaultTabController(
                length: extras.length,
                child: Column(children: [
                  TabBar(tabs: WalletTabs.labels(context, extras)),
                  Expanded(
                    child: TabBarView(children: WalletTabs.bodies(extras)),
                  ),
                ]),
              );
            }),
          ),
        ),
      );

  testWidgets('nothing registered: the wallet has its own tabs only',
      (t) async {
    await t.pumpWidget(host());
    expect(find.text('only-base'), findsOneWidget);
    expect(find.byType(Tab), findsNothing);
    expect(Places.entries('wallet.tab'), isEmpty);
  });

  testWidgets('a registered tab shows its translated title and its body',
      (t) async {
    Places.register('wallet.tab', tab('profits', 100));
    await t.pumpWidget(host());
    expect(find.text('title_profits'), findsOneWidget);
    expect(find.text('body_profits'), findsOneWidget);
  });

  testWidgets('tabs come in their order, not registration order', (t) async {
    Places.register('wallet.tab', tab('b', 200));
    Places.register('wallet.tab', tab('a', 100));
    await t.pumpWidget(host());
    expect(
      t.getTopLeft(find.text('title_a')).dx,
      lessThan(t.getTopLeft(find.text('title_b')).dx),
    );
  });

  testWidgets('the entry\'s own condition hides its tab', (t) async {
    Places.register('wallet.tab', tab('profits', 100, visible: (_) => false));
    await t.pumpWidget(host());
    expect(find.text('title_profits'), findsNothing);
    expect(find.text('only-base'), findsOneWidget);
  });

  testWidgets('a closed feature loses its tab', (t) async {
    Places.register('wallet.tab', tab('profits', 100, feature: 'agency'));
    AppFeatures.applyFromJson({'agency': {'enabled': false}});
    await t.pumpWidget(host());
    expect(find.text('title_profits'), findsNothing);
  });
}
