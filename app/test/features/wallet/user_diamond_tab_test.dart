import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_api.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_cubit.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_models.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_tab.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_panel.dart';
import 'package:general/src/features/wallet/wallet_slots.dart';

class _FakeApi implements UserDiamondApi {
  _FakeApi({this.balance = 23, this.rate = 5});

  int balance;
  int? rate;
  final List<({int amount, int expected, String key})> converts = [];
  UserDiamondRefusal? refuse;
  List<UserDiamondLine> lines = [];

  @override
  Future<UserDiamondSummary> summary() async => UserDiamondSummary(balance: balance, rate: rate);

  @override
  Future<({List<UserDiamondLine> lines, bool hasMore})> log(int page) async => (lines: lines, hasMore: false);

  @override
  Future<UserDiamondConversion> convert({required int amount, required int expectedCoins, required String key}) async {
    converts.add((amount: amount, expected: expectedCoins, key: key));
    if (refuse != null) throw refuse!;
    final coins = amount ~/ rate!;
    balance -= coins * rate!;
    lines = [UserDiamondLine(id: 99, type: 'exchanges_diamonds', amount: -coins * rate!, coins: coins, createdAt: DateTime(2026, 11, 11)), ...lines];
    return UserDiamondConversion(coins: coins, taken: coins * rate!, diamondBalance: balance, coinBalance: 0);
  }
}

/// The wallet's diamonds tab: the preview follows what is typed, the button opens only on an amount the balance and the price allow,
/// "All" fills the largest whole number of coins, and a confirmed conversion sends one amount with the coins the user was shown.
void main() {
  Widget host(UserDiamondCubit cubit) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: UserDiamondPanel(cubit: cubit))),
      );

  String preview(WidgetTester t) => t
      .widgetList<Text>(find.descendant(of: find.byKey(UserDiamondPanel.previewKey), matching: find.byType(Text)))
      .map((w) => w.data)
      .whereType<String>()
      .last;

  bool convertEnabled(WidgetTester t) {
    final button = find.descendant(of: find.byKey(UserDiamondPanel.convertButtonKey), matching: find.byType(InkWell));
    return t.widgetList<InkWell>(button).any((w) => w.onTap != null);
  }

  Future<void> open(WidgetTester t, _FakeApi api, {String key = 'attempt-key-1'}) async {
    final cubit = UserDiamondCubit(api, newKey: () => key);
    await t.pumpWidget(host(cubit));
    await t.pumpAndSettle();
  }

  testWidgets('the preview shows the whole coins the typed amount buys', (t) async {
    await open(t, _FakeApi());
    await t.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '23');
    await t.pump();
    expect(preview(t), '4');
  });

  testWidgets('the button is off for an empty, a too small and a too large amount, on for a valid one', (t) async {
    await open(t, _FakeApi());
    expect(convertEnabled(t), isFalse);
    await t.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '4');
    await t.pump();
    expect(convertEnabled(t), isFalse);
    await t.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '24');
    await t.pump();
    expect(convertEnabled(t), isFalse, reason: 'more than the balance is never trimmed for the user');
    expect(preview(t), '0');
    await t.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '23');
    await t.pump();
    expect(convertEnabled(t), isTrue);
  });

  testWidgets('"All" fills the largest whole number of coins', (t) async {
    await open(t, _FakeApi(balance: 3405, rate: 10));
    await t.tap(find.byKey(UserDiamondPanel.allButtonKey));
    await t.pump();
    expect(find.text('3400'), findsOneWidget);
    expect(preview(t), '340');
  });

  testWidgets('confirming sends the amount and the coins shown, with the attempt key, and clears the field', (t) async {
    final api = _FakeApi();
    await open(t, api, key: 'attempt-key-42');
    await t.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '23');
    await t.pump();
    await t.ensureVisible(find.byKey(UserDiamondPanel.convertButtonKey));
    await t.pumpAndSettle();
    await t.tap(find.byKey(UserDiamondPanel.convertButtonKey));
    await t.pumpAndSettle();
    // the dialog's confirm is an InkWell with a double tap: the single tap resolves after the window
    await t.tap(find.text('Convert').last);
    await t.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await t.pumpAndSettle();
    expect(api.converts, hasLength(1));
    expect(api.converts.single.amount, 23);
    expect(api.converts.single.expected, 4);
    expect(api.converts.single.key, 'attempt-key-42');
    expect(api.balance, 3);
    expect(find.text('23'), findsNothing, reason: 'the field is cleared after a conversion');
  });

  testWidgets('a price that is not set closes the conversion', (t) async {
    await open(t, _FakeApi(rate: null));
    expect(find.byKey(UserDiamondPanel.amountFieldKey), findsNothing);
    expect(find.byKey(UserDiamondPanel.convertButtonKey), findsNothing);
  });

  test('the wallet registers the tab itself in the place features use, right after coins, for every user', () {
    Places.clearPlace(walletTabPlace);
    Places.register(walletTabPlace, userDiamondTab);
    final tabs = WalletTabEntry.registered();
    expect(tabs.map((e) => e.id), [userDiamondTabId]);
    expect(tabs.single.visible, isNull, reason: 'no condition: a host sees it too');
    expect(tabs.single.balanceCard, isNull);
    Places.clearPlace(walletTabPlace);
  });
}
