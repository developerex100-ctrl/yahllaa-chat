// Not a regression test: a SCREENSHOT TOOL for the wallet of the charging agency (home, top-up, transfer, withdraw, history), drawn like the wallet's
// (test/features/wallet/wallet_walk_harness.dart): the app's theme, its design size, the app's font, over a Dio whose adapter answers with the SHAPE the server sends
// (Modules/PaymentGateways, Common::apiResponse). Each picture is <language>_<look>_<screen>.png, light and dark, English and Arabic.
//
// It does nothing unless AGENCY_WALLET_SHOTS_DIR is set. Arabic needs AGENCY_WALLET_I18N_ROOT, a checkout of the server (the words are the server's
// `database/i18n/app/ar.json` and `Modules/PaymentGateways/Resources/i18n/app/ar.json`). Optional: AGENCY_WALLET_SHOTS_LANGS (en,ar), AGENCY_WALLET_SHOTS_LOOKS (light,dark).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/charge_agency_assets.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_home.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/history_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/topup_screens.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/transfer_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/withdraw_screens.dart';
import 'package:get_it/get_it.dart';

import '../wallet/wallet_walk_harness.dart';

List<String> _list(String key, String fallback) => (Platform.environment[key] ?? fallback).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

const _method = {'id': 1, 'title': 'Bank Misr', 'photo': '', 'description': 'IBAN: EG12 0002 0001 3000 0123 4567\nAccount name: Nile Coins Ltd\nReference: your agency ID'};
const _methods = [
  _method,
  {'id': 2, 'title': 'Vodafone Cash', 'photo': '', 'description': 'Number: 010 1234 5678'},
];
const _products = [
  {'id': 7, 'coins': '1000000', 'usd': '500.00', 'discount_percent': '10.00', 'usd_due': '450.00'},
  {'id': 8, 'coins': '250000', 'usd': '130.00', 'discount_percent': null, 'usd_due': '130.00'},
  {'id': 9, 'coins': '9000000000000000', 'usd': '4500000000.00', 'discount_percent': '12.50', 'usd_due': '3937500000.00'},
];
const _stats = {
  'transfers': {'count': 12, 'coins': '3450000'},
  'topups_in': {'count': 2, 'coins': '5000000'},
  'pending': {
    'topups': {'count': 1, 'coins': '1000000'},
    'withdrawals': {'count': 1, 'coins': '200000'},
  },
  'withdrawn': {'coins': '750000'},
  'series': ['0', '120000', '50000', '800000', '0', '1400000', '1080000'],
};
const _statsBig = {
  'transfers': {'count': 4, 'coins': '9000000000000000'},
  'topups_in': {'count': 1, 'coins': '9000000000000000'},
  'pending': {
    'topups': {'count': 0, 'coins': '0'},
    'withdrawals': {'count': 0, 'coins': '0'},
  },
  'withdrawn': {'coins': '9000000000000000'},
  'series': ['0', '9000000000000000', '4500000000000000', '0', '0', '2000000000000000', '9000000000000000'],
};
const _statsZero = {
  'transfers': {'count': 0, 'coins': '0'},
  'topups_in': {'count': 0, 'coins': '0'},
  'pending': {
    'topups': {'count': 0, 'coins': '0'},
    'withdrawals': {'count': 0, 'coins': '0'},
  },
  'withdrawn': {'coins': '0'},
  'series': ['0', '0', '0', '0', '0', '0', '0'],
};
const _requests = [
  {'id': 3, 'coins': '1000000', 'usd': '500.00', 'usd_due': '450.00', 'discount_percent': '10.00', 'status': 'pending', 'reject_reason': null, 'method': 'Bank Misr', 'receipt_url': 'https://files.test/x.png', 'receipt': 'agency-topup/x.png', 'created_at': '2026-11-18 10:00', 'decided_at': null},
  {'id': 2, 'coins': '250000', 'usd': '130.00', 'usd_due': '130.00', 'discount_percent': null, 'status': 'approved', 'reject_reason': null, 'method': 'Bank Misr', 'receipt_url': 'https://files.test/y.png', 'receipt': 'agency-topup/y.png', 'created_at': '2026-11-16 09:30', 'decided_at': '2026-11-16 11:00'},
  {'id': 1, 'coins': '100000', 'usd': '50.00', 'usd_due': '50.00', 'discount_percent': null, 'status': 'rejected', 'reject_reason': 'The transfer did not arrive', 'method': 'Vodafone Cash', 'receipt_url': 'https://files.test/z.png', 'receipt': 'agency-topup/z.png', 'created_at': '2026-11-15 12:00', 'decided_at': '2026-11-15 15:10'},
];
const _wdMethod = {
  'id': 3,
  'name': 'Bank Misr',
  'image': null,
  'fee_percent': '10.00',
  'min_amount': '5.00',
  'max_amount': null,
  'instructions': '',
  'min_coins': '5000',
  'max_coins': null,
  'fields': [
    {'id': 9, 'name': 'Account number', 'type': 'number', 'required': true},
    {'id': 10, 'name': 'Account holder', 'type': 'text', 'required': true},
  ],
};
const _activity = {
  'items': [
    {'kind': 'transfer', 'id': 31, 'coins': '50000', 'usd': null, 'status': 'approved', 'at': '2026-11-18 11:20', 'counterparty': {'name': 'Omar', 'image': '', 'shape': 'circle'}},
    {'kind': 'topup', 'id': 5, 'coins': '1000000', 'usd': '450.00', 'status': 'pending', 'at': '2026-11-18 10:00', 'counterparty': {'name': 'Bank Misr', 'image': '', 'shape': 'square'}},
    {'kind': 'withdraw', 'id': 4, 'coins': '200000', 'usd': '180.00', 'status': 'pending', 'at': '2026-11-17 16:40', 'counterparty': {'name': 'Bank Misr', 'image': '', 'shape': 'square'}},
    {'kind': 'transfer', 'id': 30, 'coins': '120000', 'usd': null, 'status': 'approved', 'at': '2026-11-17 09:05', 'counterparty': {'name': 'Nile Agency', 'image': '', 'shape': 'square'}},
    {'kind': 'topup', 'id': 4, 'coins': '100000', 'usd': '50.00', 'status': 'rejected', 'at': '2026-11-15 12:00', 'counterparty': {'name': 'Bank Misr', 'image': '', 'shape': 'square'}},
  ],
  'next': null,
};

void main() {
  final out = Platform.environment['AGENCY_WALLET_SHOTS_DIR'];
  if (out == null || out.isEmpty) {
    test('does nothing unless AGENCY_WALLET_SHOTS_DIR is set', () {});
    return;
  }
  final langs = _list('AGENCY_WALLET_SHOTS_LANGS', 'en,ar');
  final looks = _list('AGENCY_WALLET_SHOTS_LOOKS', 'light,dark');
  final i18nRoot = Platform.environment['AGENCY_WALLET_I18N_ROOT'];

  setUpAll(() async {
    final fonts = await loadWalkFonts();
    if (!fonts.icons) throw StateError('the SDK\'s icon font was not found');
    if (langs.contains('ar')) {
      if (!fonts.arabic) throw StateError('no face with Arabic letters was found');
      if (i18nRoot == null || i18nRoot.isEmpty) throw StateError('Arabic shots need AGENCY_WALLET_I18N_ROOT, a checkout of the server');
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

  AgencyWalletGateway gateway() => GetIt.instance<AgencyWalletGateway>();
  ReceiptUploader uploader() => GetIt.instance<ReceiptUploader>();
  Widget home({Object? balance = '12500000', bool frozen = false}) => AgencyWalletHome(gateway: gateway(), uploader: uploader(), name: 'Nile Coins', image: '', agencyId: 41, balance: balance, frozen: frozen, onEditData: () {});

  const quote = {'coins': '5000000', 'usd': '5000.0000', 'fee_percent': '10.00', 'fee': '500.0000', 'net': '4500.0000'};
  const person = {
    'kind': 'user',
    'matches': [
      {'kind': 'user', 'name': 'Omar', 'image': '', 'ref': '7', 'uid': '7000'}
    ]
  };
  const two = {
    'kind': 'many',
    'matches': [
      {'kind': 'user', 'name': 'Omar', 'image': '', 'ref': '7', 'uid': '7000'},
      {'kind': 'agency', 'name': 'Nile Agency', 'image': '', 'ref': '7'},
    ]
  };
  const myself = {
    'kind': 'self',
    'matches': [
      {'kind': 'self', 'name': 'Sara', 'image': '', 'ref': '3', 'uid': '3000'}
    ]
  };

  final scenes = <String, ({Widget Function() page, Map<String, Object?> answers, Future<void> Function(WidgetTester t)? act})>{
    'home': (page: () => home(), answers: {'GET /agencies/stats?period=week': _stats}, act: null),
    'home_zero': (page: () => home(balance: 0), answers: {'GET /agencies/stats?period=week': _statsZero}, act: null),
    'home_big': (page: () => home(balance: '9000000000000000'), answers: {'GET /agencies/stats?period=week': _statsBig}, act: null),
    'home_frozen': (page: () => home(frozen: true), answers: {'GET /agencies/stats?period=week': _stats}, act: null),
    'topup_methods': (page: () => TopupMethodsScreen(gateway: gateway(), uploader: uploader()), answers: {'GET /agencies/topup/methods': _methods}, act: null),
    'topup_products': (page: () => TopupProductsScreen(gateway: gateway(), uploader: uploader(), method: TopupMethod.fromJson(_method)), answers: {'GET /agencies/topup/methods/1/products': _products}, act: null),
    'topup_confirm': (page: () => TopupConfirmScreen(gateway: gateway(), uploader: uploader(), method: TopupMethod.fromJson(_method), product: TopupProduct.fromJson(_products.first)), answers: {}, act: null),
    'topup_requests': (page: () => TopupRequestsScreen(gateway: gateway(), uploader: uploader()), answers: {'GET /agencies/topup/requests': _requests}, act: null),
    'topup_status_rejected': (page: () => TopupStatusScreen(request: TopupRequest.fromJson(_requests.last), gateway: gateway(), uploader: uploader()), answers: {}, act: null),
    'transfer_user': (page: () => TransferScreen(gateway: gateway(), resolveDelay: Duration.zero), answers: {'GET /agencies/resolve?q=7000': person, 'GET /agencies/withdraw/overview': {'available': '12500000', 'held': '0', 'balance': '12500000', 'rate': '1000'}}, act: (t) async {
      await t.enterText(find.byType(TextField).first, '7000');
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField).last, '50000');
    }),
    'transfer_two': (page: () => TransferScreen(gateway: gateway(), resolveDelay: Duration.zero), answers: {'GET /agencies/resolve?q=7': two}, act: (t) async {
      await t.enterText(find.byType(TextField).first, '7');
    }),
    'transfer_self': (page: () => TransferScreen(gateway: gateway(), resolveDelay: Duration.zero), answers: {
      'GET /agencies/resolve?q=3000': myself,
      'GET /agencies/withdraw/overview': {'available': '12500000', 'held': '0', 'balance': '12500000', 'rate': '1000'},
    }, act: (t) async {
      await t.enterText(find.byType(TextField).first, '3000');
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField).last, '50000');
    }),
    'transfer_notfound': (page: () => TransferScreen(gateway: gateway(), resolveDelay: Duration.zero), answers: {}, act: (t) async {
      await t.enterText(find.byType(TextField).first, '99999');
    }),
    'withdraw': (page: () => WithdrawScreen(gateway: gateway(), quoteDelay: Duration.zero), answers: {
      'GET /agencies/withdraw/overview': {'available': '12000000', 'held': '500000', 'balance': '12500000', 'rate': '1000'},
      'GET /agencies/withdraw/methods': [_wdMethod],
      'POST /agencies/withdraw/quote': quote,
    }, act: (t) async {
      await t.tap(find.byKey(const ValueKey('withdraw_method_3')));
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byKey(const ValueKey('withdraw_coins')), '5000000');
    }),
    'history': (page: () => AgencyHistoryScreen(gateway: gateway()), answers: {'GET /agencies/activity?type=all&status=all': _activity}, act: null),
  };

  for (final lang in langs) {
    for (final look in looks) {
      for (final e in scenes.entries) {
        final name = '${lang}_${look}_${e.key}';
        testWidgets(name, (tester) async {
          await withPhoneShadows(() async {
            installIdentity('default');
            answers.addAll(e.value.answers);
            await pumpWalk(tester, e.value.page(), dark: look == 'dark', rtl: lang == 'ar');
            tester.view.physicalSize = Size(tester.view.physicalSize.width, tester.view.physicalSize.height * 1.45);
            await tester.runAsync(() => precacheImage(AssetImage(ChargeAgencyAssets.coin), tester.element(find.byType(Scaffold).first)));
            await settle(tester);
            await e.value.act?.call(tester);
            await tester.pump(const Duration(milliseconds: 600));
            await settle(tester);
            expect(tester.takeException(), isNull);
            await writePng(tester, await capture(tester), out, name);
          });
        });
      }
    }
  }
}
