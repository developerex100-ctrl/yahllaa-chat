import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/spend/wallet_spend_places.dart';
import 'package:general/src/features/family/family_strings.dart';
import 'dart:io';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/components/spend_price/price_parse.dart';
import 'package:general/src/features/wallet/spend/spend_guard.dart';

/// SpendGuard (#108): the confirm dialog hands back the approved price, and a
/// price the config cannot supply falls back, never "free".
void main() {
  setUp(registerSpendPlaces);
  tearDown(Places.clear);
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_spend_call_sites_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() async => di.reset());

  Widget app(Widget home) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: home),
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => Scaffold(body: Text('route:${settings.name}')),
          ),
        ),
      );

  /// AnimatedDialog's confirm button sits in an InkWell with onDoubleTap, so
  /// a tap resolves only after the double-tap window.
  Future<void> tapDialogButton(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  group('Family: create', () {
    Widget createButton(void Function(int? price) request) => Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final approval = await SpendGuard.confirm(
                context,
                title: FamilyStrings.createFamily,
                priceConfigKey: 'family_price',
                fallbackPrice: 250000,
              );
              if (approval != null) request(approval.price);
            },
            child: const Text('create'),
          ),
        );

    testWidgets('an unreadable config price falls back to my-data, never "—"',
        (tester) async {
      SpendGuard.quoteLoader =
          ({String? priceConfigKey}) async => const SpendQuote(balance: 300000);
      final requests = <int?>[];
      await tester.pumpWidget(app(createButton(requests.add)));

      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();
      expect(find.text('250,000'), findsOneWidget);
      await tapDialogButton(tester, StringManager.confirm);

      expect(requests, [250000]);
    });
  });
}
