import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/charge_agency.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:general/src/features/payment_gateways/charge_agency_params.dart';
import 'package:general/src/features/payment_gateways/domain/entity/agency_payment_method_entity.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/agency_payment_methods_section.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/host_withdrawel_screen/view/host_withdrawel_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/search_agency_screen/view/show_shipping_agency.dart';
import 'package:get_it/get_it.dart';

import '../wallet/wallet_walk_harness.dart';

/// The agency profile and the agent card: the page ends where its content ends (no blank page under it), and "Chat" opens the conversation
/// with the agency's OWNER (users.id), also when the viewer is that owner (the walk harness's signed-in user has id 3).
void main() {
  final opened = <Map<String, Object?>>[];

  setUp(() {
    walkSetUp();
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    opened.clear();
    Places.register(
      'chats.open',
      PlaceEntry(id: 'chats', data: {
        'openConversation': (BuildContext c, Map<String, Object?> v) async => opened.add(v),
      }),
    );
  });
  tearDown(walkTearDown);

  testWidgets('a short agency profile does not scroll: no blank page under the content', (tester) async {
    const agency = ChargeAgencyInfoEntity(id: 41, name: 'Nile coins', owner: OwnerEntity(id: 9, name: 'Sara', uid: '1'));
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: agency), ratio: 1);
    await settle(tester);
    // a frame just taller than the content (measured: the list is 513 logical px at its 400 wide design): any extra padding or blank
    // under the cards turns into scroll here, which a tall frame would hide
    tester.view.physicalSize = const Size(400, 644);
    await tester.pump();
    final extents = tester.stateList<ScrollableState>(find.byType(Scrollable)).map((s) => s.position.maxScrollExtent).toList();
    expect(extents, isNotEmpty);
    expect(extents.every((e) => e == 0), isTrue, reason: 'extents $extents');
  });

  testWidgets('the profile Chat opens the owner (users.id), also when the viewer is the owner', (tester) async {
    const agency = ChargeAgencyInfoEntity(id: 41, name: 'Nile coins', owner: OwnerEntity(id: 3, name: 'Sara', uid: '1'));
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: agency), ratio: 1);
    await settle(tester);
    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(opened.single['userId'], '3');
  });

  testWidgets('no owner: Chat is off and the page says so; cards with nothing in them are not drawn', (tester) async {
    const agency = ChargeAgencyInfoEntity(id: 41, name: 'Nile coins', owner: OwnerEntity(id: 0));
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: agency), ratio: 1);
    await settle(tester);
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
    await tester.tap(find.text('Chat'), warnIfMissed: false);
    await tester.pump();
    expect(opened, isEmpty);
    expect(find.text('No owner has been appointed yet'), findsOneWidget);
    expect(find.text('Available payments'), findsNothing);
    expect(find.text('Phone number'), findsNothing);
  });

  testWidgets('a full agency shows its cards', (tester) async {
    const agency = ChargeAgencyInfoEntity(
      id: 41,
      name: 'Nile coins',
      contents: 'We sell coins',
      phone: '+20100',
      paymentMethods: [AgencyPaymentMethodEntity(id: 1, name: 'Instapay', image: '')],
      owner: OwnerEntity(id: 9, name: 'Sara', uid: '1'),
    );
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: agency), ratio: 1);
    await settle(tester);
    expect(find.text('We sell coins'), findsOneWidget);
    expect(find.text('Instapay'), findsOneWidget);
    expect(find.text('+20100'), findsOneWidget);
  });

  testWidgets('the header card ends right under its last line (the avatar overlap is layout, not a translate)', (tester) async {
    const agency = ChargeAgencyInfoEntity(id: 41, name: 'Nile coins', owner: OwnerEntity(id: 9, name: 'Sara', uid: '1'));
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: agency), ratio: 1);
    await settle(tester);
    final idLine = tester.getRect(find.byType(PublicIdView));
    final card = find
        .ancestor(of: find.byType(PublicIdView), matching: find.byType(DecoratedBox))
        .evaluate()
        .map((e) => tester.getRect(find.byElementPredicate((x) => x == e)))
        .firstWhere((r) => r.width > 300);
    // the content padding is 16; anything much bigger under the ID line is the blank the translate left
    expect(card.bottom - idLine.bottom, lessThanOrEqualTo(AppSpace.lg + 6));
  });

  const owned = ChargeAgencyInfoEntity(
    id: 41,
    name: 'Nile coins',
    phone: '+20100',
    paymentMethods: [AgencyPaymentMethodEntity(id: 1, name: 'Stripe', image: 'stripe.png')],
    owner: OwnerEntity(id: 9, name: 'Sara', uid: '1'),
  );

  testWidgets('a payment method is a card with the agent picture (a rounded square) and his own name', (tester) async {
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: owned), ratio: 1);
    await settle(tester);
    final card = find.byType(AgencyPaymentMethodCard);
    expect(card, findsOneWidget);
    final w = tester.widget<EntityImage>(find.descendant(of: card, matching: find.byType(EntityImage)));
    expect(w.image, contains('stripe.png'));
    expect(w.name, 'Stripe');
  });

  testWidgets('the phone reads left to right and sits at the end of its row in Arabic (the left edge)', (tester) async {
    await pumpWalk(tester, const ShowShippingAgency(isProfile: false, agencyData: owned), ratio: 1, rtl: true);
    await settle(tester);
    final phone = find.text('+20100');
    final dir = tester.widget<Directionality>(find.ancestor(of: phone, matching: find.byType(Directionality)).first);
    expect(dir.textDirection, TextDirection.ltr);
    expect(tester.getRect(phone).center.dx, lessThan(200));
  });

  for (final (ownerId, shown) in [(9, true), (3, false), (0, false)]) {
    testWidgets('How to charge for owner $ownerId (viewer is 3): shown=$shown', (tester) async {
      final agency = ChargeAgencyInfoEntity(id: 41, name: 'Nile coins', owner: OwnerEntity(id: ownerId, name: 'Sara', uid: '1'));
      await pumpWalk(tester, ShowShippingAgency(isProfile: false, agencyData: agency), ratio: 1);
      await settle(tester);
      expect(find.text('How to charge?'), shown ? findsOneWidget : findsNothing, reason: 'owner $ownerId');
    });
  }

  for (final owner in [9, 3]) {
    testWidgets('the agent card Chat opens ownerId $owner, not the agency id 41 (3 is the viewer)', (tester) async {
      // the test font is wider than the app's, so the card overflows its frame here; that is not what this test is about
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);
      await pumpWalk(
        tester,
        Scaffold(
          body: SizedBox(width: 400, child: CardShippingAgent(
            isDollarsValue: false,
            stopTransferButton: true,
            shippingAgentsFullDataEntity: ShippingAgentsFullDataEntity(id: 41, ownerId: owner, ownerName: 'Sara', name: 'Nile'),
          )),
        ),
        ratio: 1,
      );
      // the card overflows the 400 px test frame, so a tap would land outside it: press the button's own callback
      final button = find.descendant(of: find.byType(CommunicationButtonBody), matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StyledButton'));
      expect(button, findsOneWidget);
      (tester.widget(button) as dynamic).onPressed();
      await tester.pump();
      expect(opened.single['userId'], '$owner');
  });
  }

  testWidgets('the agents list of the coins screen is titled Shipping Agents, not Withdrawal', (tester) async {
    await pumpWalk(tester, const HostWithdrawelScreen(param: CoinsScreenParam(stopTransferButton: true, isFromCoinsScreen: true)), ratio: 1);
    expect(find.text('Shipping Agents'), findsOneWidget);
    expect(find.text('Withdrawal'), findsNothing);
  });
}
