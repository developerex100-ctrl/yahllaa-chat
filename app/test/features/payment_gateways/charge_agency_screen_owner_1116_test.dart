// Owner 2026-11-16: a charging agent has no country, his picture is a rounded square (never a circle), and his payment methods are his own
// (a free name and a picture) that the users who buy from him read as cards.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/data/model/agency_payment_method_model.dart';
import 'package:general/src/features/payment_gateways/data/model/charge_agency_info_model.dart';
import 'package:general/src/features/payment_gateways/domain/entity/agency_payment_method_entity.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/agency_payment_methods_section.dart';

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

String _read(String path) => File(path).readAsStringSync();

void main() {
  const root = 'lib/src/features/payment_gateways';

  test('the card carries the agent\'s own methods and parses a missing or malformed list as none', () {
    final card = ChargeAgencyInfoModel.fromJson({
      'id': 3,
      'payment_methods': [
        {'id': 1, 'name': 'بنك مصر 123', 'image': 'agency_payment_methods/a.png', 'sort': 1},
        {'id': 2, 'name': 'Vodafone Cash', 'image': 'agency_payment_methods/b.png', 'sort': 2},
      ],
    });
    expect(card.paymentMethods.map((m) => m.name), ['بنك مصر 123', 'Vodafone Cash']);
    expect(ChargeAgencyInfoModel.fromJson({'id': 3}).paymentMethods, isEmpty);
    expect(ChargeAgencyInfoModel.fromJson({'id': 3, 'payment_methods': 'x'}).paymentMethods, isEmpty);
    expect(AgencyPaymentMethodModel.listFrom(null), isEmpty);
  });

  testWidgets('a user who buys sees each method as a card with the agent\'s own name', (tester) async {
    await tester.pumpWidget(_host(const AgencyPaymentMethodsView(methods: [
      AgencyPaymentMethodEntity(id: 1, name: 'Instapay', image: ''),
      AgencyPaymentMethodEntity(id: 2, name: 'بنك مصر', image: ''),
    ])));
    expect(find.byType(AgencyPaymentMethodCard), findsNWidgets(2));
    expect(find.text('Instapay'), findsOneWidget);
    expect(find.text('بنك مصر'), findsOneWidget);
  });

  testWidgets('no methods draws nothing', (tester) async {
    await tester.pumpWidget(_host(const AgencyPaymentMethodsView(methods: [])));
    expect(find.byType(AgencyPaymentMethodCard), findsNothing);
  });

  testWidgets('the picture of a method is a rounded square, never a circle', (tester) async {
    await tester.pumpWidget(_host(const AgencyPaymentMethodCard(method: AgencyPaymentMethodEntity(id: 1, name: 'x', image: ''))));
    final clip = tester.widget<ClipRRect>(find.descendant(of: find.byType(UserImage), matching: find.byType(ClipRRect)).first);
    final corner = (clip.borderRadius as BorderRadius).topLeft.x;
    expect(corner, closeTo(56.w * AppRadius.entityRatio, 0.001));
    expect(corner, lessThan(56.w / 2));
  });

  test('every picture of the charging agency is an entity picture: no circle is drawn for it', () {
    for (final file in [
      '$root/presentation/agency_wallet/agency_wallet_home.dart',
      '$root/presentation/charge_agency/view/component/info_charge_agency/view/components/pick_image_body.dart',
      '$root/presentation/search_agency_screen/view/show_shipping_agency.dart',
      '$root/presentation/charge_agency/view/component/host_withdrawel_screen/view/widgets/card_shipping_agent.dart',
    ]) {
      final source = _read(file);
      expect(source, contains('EntityImage('), reason: file);
      // a circle for a picture is gone (the step number bubble of the how-to card is not a picture)
      expect(source, isNot(contains('ImageViewWidget(')), reason: '$file draws the picture with the circle widget');
      expect(source, isNot(contains('radius: 44.radius')), reason: file);
    }
  });

  test('the agency data screen has no country to choose and no list of the panel\'s payment methods', () {
    final screen = _read('$root/presentation/charge_agency/view/component/info_charge_agency/view/info_charge_agency_screen.dart');
    expect(screen, isNot(contains('CountrySelectionBody')));
    expect(screen, isNot(contains('PaymentSelectionBody')));
    expect(screen, contains('AgencyPaymentMethodsEditor'));
    expect(File('$root/presentation/charge_agency/view/component/info_charge_agency/view/components/country_selection_body.dart').existsSync(), isFalse);
    expect(_read('$root/charge_agency_strings.dart'), isNot(contains('countries and payment methods')));
  });
}
