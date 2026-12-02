import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show AppNum;
import 'package:general/src/features/wallet/diamonds/user_diamond_api.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_cubit.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_models.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_panel.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';

import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show myStore;

class _Api implements UserDiamondApi {
  _Api(this.balance);

  final int balance;

  @override
  Future<UserDiamondSummary> summary() async => UserDiamondSummary(balance: balance, rate: 1);

  @override
  Future<({List<UserDiamondLine> lines, bool hasMore})> log(int page) async => (lines: <UserDiamondLine>[], hasMore: false);

  @override
  Future<UserDiamondConversion> convert({required int amount, required int expectedCoins, required String key}) =>
      throw UnimplementedError();
}

/// Clients price $1 at tens of millions of coins: a balance reaches 100 billion and 9e15. On the narrowest phone (360 wide), left to right
/// and right to left, the coins tab and the diamonds panel draw those figures with no overflow (a figure scales down, never spills).
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  const figures = {'100 billion': '100000000000', '9e15': '9000000000000000'};

  for (final rtl in [false, true]) {
    for (final entry in figures.entries) {
      final mode = '${rtl ? 'rtl' : 'ltr'} ${entry.key}';

      testWidgets('the coins tab at 360 wide, $mode, does not overflow', (tester) async {
        answers['GET /my-store'] = myStore(coins: entry.value);
        await pumpWalk(tester, const CoinsScreen(), rtl: rtl, ratio: 1);
        tester.view.physicalSize = const Size(360, 800);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(AppNum.adaptive(entry.value, floor: true)), findsOneWidget);
      });

      testWidgets('the diamonds panel at 360 wide, $mode, does not overflow', (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final cubit = UserDiamondCubit(_Api(int.parse(entry.value)), newKey: () => 'k');
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(360, 800),
          builder: (_, __) => MaterialApp(
            builder: (context, child) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
            home: Scaffold(body: UserDiamondPanel(cubit: cubit)),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(UserDiamondPanel.amountFieldKey), entry.value);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the diamond balance takes the rest of its row, so a long figure scales down into it', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = UserDiamondCubit(_Api(23), newKey: () => 'k');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 800),
      builder: (_, __) => MaterialApp(home: Scaffold(body: UserDiamondPanel(cubit: cubit))),
    ));
    await tester.pumpAndSettle();
    final balance = find.descendant(of: find.byType(UserDiamondPanel), matching: find.byType(FittedBox)).first;
    expect(tester.getSize(balance).width, greaterThan(tester.getSize(find.byType(UserDiamondPanel)).width * 0.5));
  });
}
