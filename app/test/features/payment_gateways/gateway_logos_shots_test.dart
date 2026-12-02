// Not a regression test: a SCREENSHOT TOOL for the gateway logos on the charge page (GatewayPackagesSection) and in the two places the agency
// screens draw them (the round stack of the withdrawal screen, the selectable row of the agency screen). The seven logos are the server add-ons'
// own files (GATEWAY_LOGOS_DIR = a folder with stripe.png, paypal.png, codapay.png, opay.png, cashfree.png, googlepay.png, nowpayments.png), put in
// the picture cache under the path the server stores (images/payments/<name>.png) so the app draws them exactly as it draws a downloaded one.
// Each picture is <look>_<screen>.png (English only: the logos are the subject).
//
// It does nothing unless GATEWAY_LOGO_SHOTS_DIR is set. Optional: GATEWAY_SHOTS_LOOKS (light,dark).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/index.dart' show EndPoints;
import 'package:general/src/features/payment_gateways/payment_gateways_module.dart';
import 'package:general/src/features/payment_gateways/presentation/bloc/fetch_coins/fetch_coins_bloc.dart';
import 'package:general/src/features/payment_gateways/presentation/bloc/fetch_coins/fetch_coins_event.dart';
import 'package:general/src/features/payment_gateways/presentation/gateway_packages_section.dart';
import 'package:get_it/get_it.dart';

import '../wallet/wallet_walk_harness.dart';

const _logos = {
  'strip': 'stripe.png',
  'paypal': 'paypal.png',
  'codapay': 'codapay.png',
  'opay': 'opay.png',
  'cash_free': 'cashfree.png',
  'google_pay': 'googlepay.png',
  'nowpayments': 'nowpayments.png',
};

Map<String, Object?> _coin(int id, int gateway, int coins, num usd) => {
      'id': id,
      'usd': usd,
      'coin': coins,
      'status': 1,
      'sort': id,
      'payment_gateway_id': gateway,
      'created_at': '2026-11-01T00:00:00.000000Z',
      'updated_at': '2026-11-01T00:00:00.000000Z',
    };

Map<String, Object?> _gateway(int id, String type, String file) => {
      'id': id,
      'title': type,
      'type': type,
      'photo': 'images/payments/$file',
      'created_at': '2026-11-01T00:00:00.000000Z',
      'updated_at': '2026-11-01T00:00:00.000000Z',
      'coins': [_coin(id * 10 + 1, id, 700, 1), _coin(id * 10 + 2, id, 3500, 5), _coin(id * 10 + 3, id, 7500, 10)],
    };

void main() {
  final out = Platform.environment['GATEWAY_LOGO_SHOTS_DIR'];
  if (out == null || out.isEmpty) {
    test('does nothing unless GATEWAY_LOGO_SHOTS_DIR is set', () {});
    return;
  }
  final logosDir = Platform.environment['GATEWAY_LOGOS_DIR'] ?? '';
  final looks = (Platform.environment['GATEWAY_SHOTS_LOOKS'] ?? 'light,dark').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  setUpAll(() async {
    final fonts = await loadWalkFonts();
    if (!fonts.icons) throw StateError('the SDK\'s icon font was not found');
    Directory(out).createSync(recursive: true);
  });
  late Directory home;
  setUp(() {
    // the picture cache lives under EndPoints.localPath, which is empty in a test: the files would land on the root of the drive. They go to a temp folder.
    home = Directory.systemTemp.createTempSync("gateway_logo_shots");
    EndPoints.androidPath = home.path;
    walkSetUp();
    PaymentGatewaysModule().registerDependencies(GetIt.instance);
    final cache = AssetCacheManager().getCachePath();
    if (EndPoints.localPath.isEmpty || !cache.startsWith(Directory.systemTemp.path)) throw StateError("the picture cache is not under a temp folder: $cache");
    for (final file in _logos.values) {
      final source = File('$logosDir/$file');
      if (!source.existsSync()) throw StateError('no logo at ${source.path}');
      final target = File('$cache/images/payments/$file');
      target.parent.createSync(recursive: true);
      target.writeAsBytesSync(source.readAsBytesSync());
    }
  });
  tearDown(() async {
    await walkTearDown();
    EndPoints.androidPath = "";
    if (home.existsSync()) home.deleteSync(recursive: true);
  });

  final listed = [for (var i = 0; i < _logos.length; i++) _gateway(i + 1, _logos.keys.elementAt(i), _logos.values.elementAt(i))];

  for (final look in looks) {
    for (final open in [false, true]) {
      final name = '${look}_${open ? 'expanded' : 'charge_page'}';
      testWidgets(name, (tester) async {
        await withPhoneShadows(() async {
          installIdentity('default');
          answers['GET /coins/payment'] = listed;
          await pumpWalk(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: const GatewayPackagesSection()))), dark: look == 'dark');
          GetIt.instance<FetchCoinsBloc>().add(const FetchCoinsEvent());
          await settle(tester);
          for (var i = 0; i < 6; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
            await tester.pump(const Duration(milliseconds: 100));
          }
          await settle(tester);
          if (open) {
            await tester.tap(find.byType(ExpansionTile).first);
            await tester.pump(const Duration(milliseconds: 400));
            await settle(tester);
          }
          expect(tester.takeException(), isNull);
          await writePng(tester, await capture(tester), out, name);
        });
      });
    }
  }
}
