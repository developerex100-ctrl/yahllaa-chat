import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_api.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_cubit.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_models.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_panel.dart';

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

/// A wallet balance adapts to its size and never reads more than it is: small in full (23,456), big shortened and cut down, never rounded up
/// (999,999 is 999.9K, not 1M). A spend confirmation keeps every amount whole.
void main() {
  Widget host(int balance) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: UserDiamondPanel(cubit: UserDiamondCubit(_Api(balance), newKey: () => 'k')))),
      );

  testWidgets('the diamond balance: small is whole, big is shortened and floored', (tester) async {
    await tester.pumpWidget(host(23456));
    await tester.pumpAndSettle();
    expect(find.text('23,456'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(999999));
    await tester.pumpAndSettle();
    expect(find.text('999.9K'), findsOneWidget, reason: 'floor, not 1M');
    expect(find.text('1M'), findsNothing);
  });

  test('the coins header balance is adaptive with floor, and the spend dialog amounts stay full', () {
    final bar = File('lib/src/features/wallet/presentation/components/coins_tab_bar.dart').readAsStringSync();
    expect(bar, contains('AppNum.adaptive(balance.coins, floor: true)'));
    expect(bar, isNot(contains('AppNum.full(')));
    final dialog = File('lib/src/features/wallet/spend/spend_confirm_dialog.dart').readAsStringSync();
    expect(dialog, contains('static String _fmt(int value) => AppNum.full(value);'));
    expect(dialog, isNot(contains('AppNum.adaptive')));
    expect(dialog, isNot(contains('AppNum.compact')));
  });
}
