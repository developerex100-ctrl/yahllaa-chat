import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/charge_agency.dart';
import 'package:general/src/features/payment_gateways/domain/base_repo/charge_agency_base_repo.dart';
import 'package:general/src/features/payment_gateways/gateway_company_names.dart';

import 'dart_source_calls.dart';

/// Every text the payment features show goes through the translation system, except the names of the companies behind the gateways.
///
/// 1. A toast is handed a message that "arrives already translated" (AppToast.show says so): a bare `ChargeAgencyStrings.x` /
///    `StringManager.x` or a literal there reads English on an Arabic phone. "you can't charge to your agency", "Add Some Data" and
///    "Loading..." did (the coverage tool lists them as unproven: argument 2 of error() is never translated).
/// 2. A gateway row is headed with the company's name ("Stripe", "OPay", "PayPal"...), the same in every language: it is not a key of the
///    translation system, so no bundle can change it and no translator can damage it.
const _toast = r'AppToast\s*\.\s*(?:show|success|error|warning|info)\s*\(';

/// The toast calls of [source] whose message is an English text of the app that nothing translated: [what] per call.
List<String> untranslatedToasts(String source, String name) {
  final out = <String>[];
  for (final call in callsMatching(source, RegExp('(?<![\\w\$.])$_toast'))) {
    final args = topLevelArguments(call);
    if (args.length < 2 || RegExp(r'^\s*\w+\s*:').hasMatch(args[1])) continue;
    final message = args[1].trim();
    final member = RegExp(r'^(?:\w*Strings|StringManager)\s*\.\s*\w+$').hasMatch(message);
    final literal = RegExp('^[\'"]([^\'"]*)[\'"]\$').firstMatch(message);
    final english = literal != null && RegExp(r'[A-Za-z؀-ۿ]').hasMatch(literal.group(1)!);
    if (member || english) out.add('$name:${lineOf(source, call)} ${call.replaceAll(RegExp(r'\s+'), ' ')}');
  }
  return out;
}

/// The headings of a gateway list that are not drawn as they are: a `TextWidget(GatewayCompanyNames.heading(...))` without
/// `isTranslate: false` would hand the company's name to the translation.
List<String> translatedHeadings(String source, String name) {
  final out = <String>[];
  for (final call in callsTo(source, 'TextWidget(')) {
    if (!call.contains('GatewayCompanyNames.heading(')) continue;
    if (namedArguments(call)['isTranslate'] != 'false') out.add('$name:${lineOf(source, call)} ${call.replaceAll(RegExp(r'\s+'), ' ')}');
  }
  return out;
}

class _NoRepository extends Fake implements ChargeAgencyBaseRepository {}

void main() {
  final sources = paymentSources();
  String source(String file) => sources.entries.firstWhere((e) => e.key.endsWith('/$file')).value;

  group('a toast is never handed an English text of the app', () {
    test('no toast of the payment features does', () {
      final found = <String>[];
      sources.forEach((path, text) => found.addAll(untranslatedToasts(text, path)));
      expect(found, isEmpty);
    });

    test('the scan sees the toasts (a scan that finds none proves nothing)', () {
      final n = sources.values.fold<int>(0, (a, s) => a + callsMatching(s, RegExp('(?<![\\w\$.])$_toast')).length);
      expect(n, greaterThanOrEqualTo(20));
    });

    test('the scan is proved on the shapes that were in the code, and on what it lets through', () {
      expect(untranslatedToasts('AppToast.error(context, ChargeAgencyStrings.stopCharge);', 's'), hasLength(1));
      expect(untranslatedToasts('AppToast.error(context, ChargeAgencyStrings.addSomeData2);', 's'), hasLength(1));
      expect(untranslatedToasts('AppToast.success(event.context!, StringManager.loading);', 's'), hasLength(1));
      expect(untranslatedToasts("AppToast.error(context, 'Something failed');", 's'), hasLength(1));
      expect(untranslatedToasts('AppToast.error(context, "فشل");', 's'), hasLength(1));
      expect(untranslatedToasts('AppToast.info(context,\n    ChargeAgencyStrings.stopCharge,\n    title: x);', 's'), hasLength(1));
      // translated, from the server, a spinner with no text, a named message
      expect(untranslatedToasts('AppToast.error(context, ChargeAgencyStrings.stopCharge.tr());', 's'), isEmpty);
      expect(untranslatedToasts('AppToast.error(context, state.error ?? "");', 's'), isEmpty);
      expect(untranslatedToasts("AppToast.show(context, '', tone: AppToastTone.success, loading: true);", 's'), isEmpty);
      expect(untranslatedToasts('AppToast.error(context, message: ChargeAgencyStrings.stopCharge);', 's'), isEmpty);
      expect(untranslatedToasts('MyAppToast.error(context, ChargeAgencyStrings.stopCharge);', 's'), isEmpty);
    });

    for (final site in {
      'save_button_body.dart': 'ChargeAgencyStrings.addSomeData2.tr()',
      'update_charge_agency_bloc.dart': 'StringManager.loading.tr()',
    }.entries) {
      test('${site.key}: without its .tr() the real file is caught', () {
        final real = source(site.key);
        expect(real, contains(site.value));
        expect(untranslatedToasts(real, site.key), isEmpty);
        final mutated = real.replaceFirst(site.value, site.value.replaceFirst('.tr()', ''));
        expect(untranslatedToasts(mutated, site.key), hasLength(1));
      });
    }
  });

  group('Save with nothing chosen', () {
    tearDown(() async {
      await GetIt.instance.reset();
    });

    testWidgets('says "Add Some Data" in the language of the phone', (tester) async {
      Localization.load(const Locale('ar'), translations: Translations({'Add Some Data': 'أضف بعض المعلومات'}));
      final bloc = UpdateChargeAgencyBloc(updateChargeAgencyUC: UpdateAgencyInfoUC(repository: _NoRepository()));
      GetIt.instance.registerSingleton<UpdateChargeAgencyBloc>(bloc);
      addTearDown(bloc.close);

      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: SaveButtonBody(bloc: bloc, state: const GetChargeAgencyStates())))),
      ));
      await tester.tap(find.byType(SaveButtonBody));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('أضف بعض المعلومات'), findsOneWidget);
      expect(find.text('Add Some Data'), findsNothing);

      AppToast.resetForTest();
      await tester.pump();
    });
  });

  group('the company names of the gateways', () {
    test('a known type is drawn as its company writes it', () {
      expect({for (final t in ['strip', 'google_pay', 'opay', 'paypal', 'nowpayments', 'codapay', 'cash_free']) t: GatewayCompanyNames.heading(t)}, {
        'strip': 'Stripe',
        'google_pay': 'Google Play',
        'opay': 'OPay',
        'paypal': 'PayPal',
        'nowpayments': 'NowPayments',
        'codapay': 'Codapay',
        'cash_free': 'Cashfree',
      });
    });

    test('any other type is what the server sent, and nothing is made up for no type', () {
      expect(GatewayCompanyNames.heading('cashfree'), 'cashfree');
      expect(GatewayCompanyNames.heading('Vodafone Cash'), 'Vodafone Cash');
      expect(GatewayCompanyNames.heading(null), '');
    });

    test('both gateway lists draw the heading without translating it', () {
      for (final file in ['recharge_coins_screen.dart', 'gateway_packages_section.dart']) {
        final text = source(file);
        expect(callsTo(text, 'TextWidget(').where((c) => c.contains('GatewayCompanyNames.heading(')), isNotEmpty, reason: file);
        expect(translatedHeadings(text, file), isEmpty);
        // the shape that would hand the company name to the translation
        final mutated = text.replaceAll(RegExp(r'isTranslate:\s*false,\s*(?=style:\s*context\.bodyMedium\.bold)'), '');
        expect(mutated, isNot(text), reason: '$file: the mutation changed nothing');
        expect(translatedHeadings(mutated, file), isNotEmpty);
      }
    });

    test('the lists no longer read the old label map', () {
      expect(sources.values.where((s) => s.contains('gatewayLabels') || s.contains('PaymentGatewaysStrings')), isEmpty);
    });

    testWidgets('a bundle that holds a translation of "Stripe" does not change the name', (tester) async {
      Localization.load(const Locale('ar'), translations: Translations({'Stripe': 'ستريب', 'cashfree': 'كاش فري'}));
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Column(children: [
              TextWidget(GatewayCompanyNames.heading('strip'), isTranslate: false),
              TextWidget(GatewayCompanyNames.heading('cashfree'), isTranslate: false),
            ]),
          ),
        ),
      ));

      expect(find.text('Stripe'), findsOneWidget);
      expect(find.text('ستريب'), findsNothing);
      expect(find.text('cashfree'), findsOneWidget, reason: 'what the server sent is data: it is not looked up as a key either');
    });
  });
}
