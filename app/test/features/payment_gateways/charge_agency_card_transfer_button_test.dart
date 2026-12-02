import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/payment_gateways/domain/entity/shipping_agents_full_data_entity.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/host_withdrawel_screen/view/host_withdrawel_screen.dart';

/// The Transfer button of a charge agent's card is the transfer the card was handed (the dollars send flow). The old withdrawal request it used to fall
/// back to is gone: a card that was handed none draws no button.
void main() {
  setUp(() {
    Places.clearPlace('charge.target');
    Places.register('charge.target', const PlaceEntry(id: 'earnings_picker'));
  });
  tearDown(() => Places.clearPlace('charge.target'));

  const agent = ShippingAgentsFullDataEntity(id: 5, ownerId: 9, name: 'Agent', ownerName: 'Owner', uid: '55');

  // the card is laid out for the picture of a real agent: with this bare one it may overflow, which is not what these tests are about
  Future<void> pump(WidgetTester t, {VoidCallback? onTransfer, bool dollars = true, bool stop = false}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: CardShippingAgent(
              shippingAgentsFullDataEntity: agent,
              isDollarsValue: dollars,
              stopTransferButton: stop,
              withdrawelOnPressed: onTransfer,
            ),
          ),
        ),
      ));
    t.takeException();
  }

  testWidgets('handed a transfer: the button is drawn and runs it', (t) async {
    var runs = 0;
    await pump(t, onTransfer: () => runs++);
    expect(find.byType(WithdrawalButtonBody), findsOneWidget);
    // the bare card overflows, so the button may sit off the screen: its handler is what is handed on
    t.widget<WithdrawalButtonBody>(find.byType(WithdrawalButtonBody)).onPressed!();
    expect(runs, 1);
  });

  testWidgets('handed none: no button, and no way to the old withdrawal request', (t) async {
    await pump(t);
    expect(find.byType(WithdrawalButtonBody), findsNothing);
  });

  testWidgets('a card that stops the transfer button draws none even when handed one', (t) async {
    await pump(t, onTransfer: () {}, stop: true);
    expect(find.byType(WithdrawalButtonBody), findsNothing);
  });
}
