import 'package:general/src/core/base/places.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/features/wallet/presentation/view/components/wallet_topup_rows.dart';

/// The wallet draws the extra ways to top up that features register and names
/// none of them: with nothing registered (a build without the charge-agency
/// feature) there is no row, and a registered row opens whatever its feature
/// says. Before this the coins tab imported the agency's screen and drew the
/// "charge from an agency" row itself.
void main() {
  tearDown(() {
    Places.clearPlace('wallet.topup');
    AppFeatures.reset();
  });

  Widget host() => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => const MaterialApp(home: Scaffold(body: WalletTopUpRows())),
      );

  PlaceEntry method(String id, int order,
          {void Function(BuildContext)? onTap,
          bool Function(BuildContext)? visible,
          String? feature}) =>
      PlaceEntry(
          id: id,
          order: order,
          feature: feature,
          data: {
            'titleKey': id,
            'onTap': onTap ?? (_) {},
            if (visible != null) 'visible': visible,
          });

  testWidgets('nothing registered: the wallet draws no top-up row', (t) async {
    await t.pumpWidget(host());
    expect(find.byType(GestureDetector), findsNothing);
    expect(find.byKey(const ValueKey('wallet_topup_charge_agency')), findsNothing);
  });

  testWidgets('a registered method gets a row and its tap runs its own handler',
      (t) async {
    var taps = 0;
    Places.register('wallet.topup', method('charge_agency', 1, onTap: (_) => taps++));
    await t.pumpWidget(host());

    final row = find.byKey(const ValueKey('wallet_topup_charge_agency'));
    expect(row, findsOneWidget);
    await t.tap(find.text('charge_agency'));
    expect(taps, 1);
  });

  testWidgets('the entry\'s own condition hides its row', (t) async {
    Places.register('wallet.topup', method('charge_agency', 1, visible: (_) => false));
    await t.pumpWidget(host());
    expect(find.byKey(const ValueKey('wallet_topup_charge_agency')), findsNothing);
  });

  testWidgets('a closed feature loses its row', (t) async {
    Places.register('wallet.topup', method('charge_agency', 1, feature: 'charge_agency'));
    AppFeatures.applyFromJson({'charge_agency': {'enabled': false}});
    await t.pumpWidget(host());
    expect(find.byKey(const ValueKey('wallet_topup_charge_agency')), findsNothing);
  });

  testWidgets('rows come in order', (t) async {
    Places.register('wallet.topup', method('b_second', 2));
    Places.register('wallet.topup', method('a_first', 1));
    await t.pumpWidget(host());
    final first = t.getTopLeft(find.byKey(const ValueKey('wallet_topup_a_first')));
    final second = t.getTopLeft(find.byKey(const ValueKey('wallet_topup_b_second')));
    expect(first.dy, lessThan(second.dy));
  });
}
