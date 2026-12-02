// Not a regression test: a SCREENSHOT TOOL for the gateways' coin packages, the block the wallet's coins tab draws (GatewayPackagesSection), drawn like
// the wallet's (test/features/wallet/wallet_shots_test.dart): the app's theme, its design size on a 400x900 frame, the app's font, over a Dio whose
// adapter answers with the SHAPE the server sends for GET /coins/payment (Common::apiResponse). Each picture is <language>_<look>_<screen>.png:
//   gateways_on   the server lists the gateways whose keys are stored and whose switch is on
//   no_keys       no gateway has its keys stored, the server lists none, the section shows its empty state
//   expanded      one gateway opened to its packages
//
// It does nothing unless GATEWAY_SHOTS_DIR is set. Arabic needs GATEWAY_I18N_ROOT, a checkout of the server (the words are the server's
// `database/i18n/app/ar.json` and `Modules/PaymentGateways/Resources/i18n/app/ar.json`). Optional: GATEWAY_SHOTS_LANGS (en,ar), GATEWAY_SHOTS_LOOKS (light,dark).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/payment_gateways/payment_gateways_module.dart';
import 'package:general/src/features/payment_gateways/presentation/bloc/fetch_coins/fetch_coins_bloc.dart';
import 'package:general/src/features/payment_gateways/presentation/bloc/fetch_coins/fetch_coins_event.dart';
import 'package:general/src/features/payment_gateways/presentation/gateway_packages_section.dart';
import 'package:get_it/get_it.dart';

import '../wallet/wallet_walk_harness.dart';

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

Map<String, Object?> _gateway(int id, String title, String type) => {
      'id': id,
      'title': title,
      'type': type,
      'photo': '',
      'created_at': '2026-11-01T00:00:00.000000Z',
      'updated_at': '2026-11-01T00:00:00.000000Z',
      'coins': [_coin(id * 10 + 1, id, 700, 1), _coin(id * 10 + 2, id, 3500, 5), _coin(id * 10 + 3, id, 7500, 10)],
    };

List<String> _list(String key, String fallback) => (Platform.environment[key] ?? fallback).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

void main() {
  final out = Platform.environment['GATEWAY_SHOTS_DIR'];
  if (out == null || out.isEmpty) {
    test('does nothing unless GATEWAY_SHOTS_DIR is set', () {});
    return;
  }
  final langs = _list('GATEWAY_SHOTS_LANGS', 'en,ar');
  final looks = _list('GATEWAY_SHOTS_LOOKS', 'light,dark');
  final i18nRoot = Platform.environment['GATEWAY_I18N_ROOT'];

  setUpAll(() async {
    final fonts = await loadWalkFonts();
    if (!fonts.icons) throw StateError('the SDK\'s icon font was not found');
    if (langs.contains('ar')) {
      if (!fonts.arabic) throw StateError('no face with Arabic letters was found');
      if (i18nRoot == null || i18nRoot.isEmpty) throw StateError('Arabic shots need GATEWAY_I18N_ROOT, a checkout of the server');
      Map<String, dynamic> read(String path) => jsonDecode(File('$i18nRoot/$path').readAsStringSync()) as Map<String, dynamic>;
      walkArabic = {...read('database/i18n/app/ar.json'), ...read('Modules/PaymentGateways/Resources/i18n/app/ar.json')};
    }
    Directory(out).createSync(recursive: true);
  });
  setUp(() {
    walkSetUp();
    PaymentGatewaysModule().registerDependencies(GetIt.instance);
  });
  tearDown(walkTearDown);

  final listed = [_gateway(1, 'strip', 'strip'), _gateway(2, 'paypal', 'paypal'), _gateway(3, 'codapay', 'codapay'), _gateway(4, 'nowpayments', 'nowpayments')];

  final screens = <String, ({List<Object?> rows, bool open})>{
    'gateways_on': (rows: listed, open: false),
    'no_keys': (rows: const <Object?>[], open: false),
    'expanded': (rows: listed, open: true),
  };

  for (final lang in langs) {
    for (final look in looks) {
      for (final e in screens.entries) {
        final name = '${lang}_${look}_${e.key}';
        testWidgets(name, (tester) async {
          await withPhoneShadows(() async {
            installIdentity('default');
            answers['GET /coins/payment'] = e.value.rows;
            await pumpWalk(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: const GatewayPackagesSection()))), dark: look == 'dark', rtl: lang == 'ar');
            GetIt.instance<FetchCoinsBloc>().add(const FetchCoinsEvent());
            await settle(tester);
            if (e.value.open) {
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
}
