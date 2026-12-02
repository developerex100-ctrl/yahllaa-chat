// Not a regression test: a SCREENSHOT TOOL for the charge agency screens, drawn like the wallet's (test/features/wallet/wallet_shots_test.dart):
// the app's theme, its design size on a 400x900 frame, the app's font, over a Dio whose adapter answers with the SHAPE the server sends
// (Modules/PaymentGateways ChargeAgencyCardResource, Common::apiResponse). Each picture is <language>_<look>_<screen>.png.
//
// It does nothing unless CHARGE_AGENCY_SHOTS_DIR is set. Arabic needs CHARGE_AGENCY_I18N_ROOT, a checkout of the server (the words are the
// server's `database/i18n/app/ar.json` and `Modules/PaymentGateways/Resources/i18n/app/ar.json`). Optional: CHARGE_AGENCY_SHOTS_LANGS (en,ar),
// CHARGE_AGENCY_SHOTS_LOOKS (light,dark).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/details_charge_agency/view/details_charge_agency_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/view/component/info_charge_agency/view/info_charge_agency_screen.dart';
import 'package:get_it/get_it.dart';

import '../wallet/wallet_walk_harness.dart';

const _card = {
  'id': 41,
  'name': 'Nile coins',
  'img': '',
  'owner': {'id': 3, 'name': 'Sara', 'uid': '1234567', 'profile': {'image': ''}},
  'status': 1,
  'contents': '',
  'phone': '+201000000000',
  'notice': '',
  'url': '',
  'payments': [],
  'countries': [],
  'coins': 12500,
  'dollar': 0,
  'salaryTransfer': 0,
  'earning_transfer_balance_usd': 0.0,
};

List<String> _list(String key, String fallback) => (Platform.environment[key] ?? fallback).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

void main() {
  final out = Platform.environment['CHARGE_AGENCY_SHOTS_DIR'];
  if (out == null || out.isEmpty) {
    test('does nothing unless CHARGE_AGENCY_SHOTS_DIR is set', () {});
    return;
  }
  final langs = _list('CHARGE_AGENCY_SHOTS_LANGS', 'en,ar');
  final looks = _list('CHARGE_AGENCY_SHOTS_LOOKS', 'light,dark');
  final i18nRoot = Platform.environment['CHARGE_AGENCY_I18N_ROOT'];

  setUpAll(() async {
    final fonts = await loadWalkFonts();
    if (!fonts.icons) throw StateError('the SDK\'s icon font was not found');
    if (langs.contains('ar')) {
      if (!fonts.arabic) throw StateError('no face with Arabic letters was found');
      if (i18nRoot == null || i18nRoot.isEmpty) throw StateError('Arabic shots need CHARGE_AGENCY_I18N_ROOT, a checkout of the server');
      Map<String, dynamic> read(String path) => jsonDecode(File('$i18nRoot/$path').readAsStringSync()) as Map<String, dynamic>;
      walkArabic = {...read('database/i18n/app/ar.json'), ...read('Modules/PaymentGateways/Resources/i18n/app/ar.json')};
    }
    Directory(out).createSync(recursive: true);
  });
  setUp(() {
    walkSetUp();
    ChargeAgencyModule().registerDependencies(GetIt.instance);
  });
  tearDown(walkTearDown);

  final screens = <String, ({Widget Function() page, Map<String, Object?> answers})>{
    'info': (page: () => const InfoChargeAgencyScreen(), answers: {'GET /agencies/get-info': _card}),
    'history_empty': (page: () => const DetailsChargeAgency(), answers: {}),
    'history_error': (page: () => const DetailsChargeAgency(), answers: {'GET /agencies/charge-agent-history': '{"success":false,"message":"x","data":null}'}),
  };

  for (final lang in langs) {
    for (final look in looks) {
      for (final e in screens.entries) {
        final name = '${lang}_${look}_${e.key}';
        testWidgets(name, (tester) async {
          await withPhoneShadows(() async {
            installIdentity('default');
            answers.addAll(e.value.answers);
            await pumpWalk(tester, e.value.page(), dark: look == 'dark', rtl: lang == 'ar');
            await settle(tester);
            expect(tester.takeException(), isNull);
            await writePng(tester, await capture(tester), out, name);
          });
        });
      }
    }
  }
}
