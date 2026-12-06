import '../../support/translation_files.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'dart:convert';
import 'dart:io';

// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/domain/use_case/search_user_agency_uc.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/search_manager/search_user_agency_bloc.dart';
import 'package:general/src/features/agency/domain/use_case/get_charge_rates_use_case.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/charge_rates/charge_rates_bloc.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/dollars_view.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_shared_widgets.dart';

/// THE WALLET "SEND" SHEETS, AS THE OWNER SEES THEM (demo build 61).
///
/// "Send to User" / "Send to Shipping Agent" opened a transparent sheet: its
/// title, notice, ID field and empty state were drawn straight over the wallet
/// page. The sheets were painted with [ColorManager.scaffoldBg], which goes
/// transparent whenever the panel paints the page (a body-theme design). The
/// empty state also said "No found data yet !!" twice.
///
/// Each sheet is opened the way the app opens it ([showWalletSheet], which
/// opens the kit's bottom sheet and paints it with the card role of the panel)
/// under every way the page can be painted, and what the sheet itself paints
/// behind its content must cover the page completely.

class _SearchUc extends Fake implements SearchUserAgencyUc {}

class _RatesUc extends Fake implements GetChargeRatesUseCase {}

void _loadLanguage(String code) {
  final map = code == 'en'
      ? <String, dynamic>{}
      : translationsOf('$code')
          as Map<String, dynamic>;
  Localization.load(Locale(code), translations: Translations(map));
}

/// One way the wallet page can be painted.
class _Look {
  final String name;
  final bool bodyTheme;
  final bool dark;

  const _Look(
    this.name, {
    this.bodyTheme = false,
    this.dark = false,
  });
}

const _looks = [
  _Look('light'),
  _Look('dark', dark: true),
  _Look('body-theme design, light', bodyTheme: true),
  _Look('body-theme design, dark', bodyTheme: true, dark: true),
];

Future<void> _apply(_Look look) async {
  AppThemeMode.setForTest(look.dark ? ThemeChoice.dark : ThemeChoice.light);
  final box = Hive.box(KeysManager.USER_BOX);
  await box.clear();
  if (look.bodyTheme) {
    await box.put(KeysManager.IS_BODY_THEME_ENABLED_KEY, true);
    await box.put(KeysManager.BODY_THEME_TYPE_KEY, 'image');
  }
  await box.put(KeysManager.IS_DARK_MODE_ENABLED_KEY, look.dark);
}

/// Opens a sheet from a button on a page, as a wallet screen does.
Future<void> _pumpAndOpen(
  WidgetTester tester,
  void Function(BuildContext context) open,
) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => open(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  // Not pumpAndSettle: the empty-state Lottie loops forever.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// A wallet sheet, opened the way the app opens it.
Future<void> _open(WidgetTester tester, WidgetBuilder builder) {
  return _pumpAndOpen(
    tester,
    (context) => showWalletSheet(context: context, builder: builder),
  );
}

/// The fill a widget paints behind its child, or null when it paints none.
Color? _fillOf(Element element) {
  final widget = element.widget;
  if (widget is Material) {
    if (widget.type == MaterialType.transparency) return null;
    return widget.color ??
        (widget.type == MaterialType.canvas
            ? Theme.of(element).canvasColor
            : null);
  }
  if (widget is DecoratedBox && widget.decoration is BoxDecoration) {
    return (widget.decoration as BoxDecoration).color;
  }
  if (widget is ColoredBox) return widget.color;
  return null;
}

/// How much of the page is left behind the sheet that holds [content]: every
/// fill from the content out to the edge of the sheet is laid over the one below
/// it, and a fill of alpha `a` lets `1 - a` of what is under it through. 0.0 is
/// a sheet that covers the page, 1.0 is one that shows it whole. Only the fills
/// OUTSIDE [content] count: a tile of its own on a transparent sheet does not
/// make the sheet opaque.
double _pageThroughSheet(WidgetTester tester, Finder content) {
  var through = 1.0;
  var insideSheet = false;
  tester.element(content.first).visitAncestorElements((element) {
    if (element.widget is BottomSheet) {
      insideSheet = true;
      return false;
    }
    final fill = _fillOf(element);
    if (fill != null) through *= 1 - fill.a;
    return true;
  });
  expect(insideSheet, isTrue, reason: 'the content must sit inside the sheet');
  return through;
}

void _expectCovered(double through, String where) {
  expect(through, closeTo(0, 1e-6),
      reason: '$where is see-through: ${(through * 100).round()}% of the page '
          'shows behind it');
}

void _expectOpaque(Color? c, String where) {
  expect(c, isNotNull, reason: '$where has no fill');
  expect(c!.a, 1.0, reason: '$where is see-through ($c)');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('wallet_sheets_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    _loadLanguage('en');
    di.registerSingleton<SearchUserAgencyBloc>(
        SearchUserAgencyBloc(_SearchUc()));
    di.registerSingleton<ChargeRatesBloc>(
        ChargeRatesBloc(getChargeRatesUseCase: _RatesUc()));
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    await Hive.box(KeysManager.USER_BOX).clear();
    await di.reset();
  });

  for (final look in _looks) {
    group(look.name, () {
      setUp(() => _apply(look));

      test('the sheet token is opaque', () {
        _expectOpaque(AppRole.surface, 'AppRole.surface');
      });

      testWidgets('the Send chooser sits on an opaque sheet', (tester) async {
        await _open(
          tester,
          (_) => SendOptionsSheet(
            onSendToMyself: () {},
            onSendToUser: () {},
            onSendToShippingAgent: () {},
          ),
        );

        expect(find.text(AgencyStrings.sendToMyself), findsOneWidget);
        _expectCovered(
          _pageThroughSheet(tester, find.byType(SendOptionsSheet)),
          'the Send chooser',
        );
      });

      for (final type in [1, 0]) {
        final title = type == 1
            ? AgencyStrings.sendToUser
            : AgencyStrings.sendToShippingAgent;

        testWidgets('"$title" sits on an opaque sheet, one empty state',
            (tester) async {
          await _open(
            tester,
            (_) => SendTransferSheet(
              type: type,
              sendCharge: (_, {required targetId, required type, required usd}) {},
            ),
          );

          final sheet = find.byType(SendTransferSheet);
          _expectCovered(_pageThroughSheet(tester, sheet), '"$title"');
          // the title and the notice are the sheet's own, laid on that surface
          expect(find.descendant(of: sheet, matching: find.text(title)),
              findsWidgets);
          expect(
              find.descendant(
                  of: sheet, matching: find.text(AgencyStrings.transferNote)),
              findsWidgets);

          expect(find.text(AgencyStrings.noDataAvailable), findsOneWidget);
          expect(find.text(StringManager.noDataYet), findsNothing);
        });
      }
    });
  }

  group('the measure', () {
    setUp(() => _apply(const _Look('body-theme design', bodyTheme: true)));

    testWidgets(
        'sees the sheet of build 61: painted with the page colour it shows the page whole',
        (tester) async {
      await _pumpAndOpen(
        tester,
        (context) => showModalBottomSheet<void>(
          context: context,
          backgroundColor: ColorManager.scaffoldBg,
          builder: (_) => const Text('on the page colour'),
        ),
      );

      expect(ColorManager.scaffoldBg.a, 0.0,
          reason: 'a body-theme design leaves the page colour transparent');
      expect(_pageThroughSheet(tester, find.text('on the page colour')), 1.0);
    });
  });

  test('the empty-state and notice copy reads correctly', () {
    expect(AgencyStrings.noDataAvailable, 'No data available');
    expect(
        AgencyStrings.transferNote,
        'Contact the agency first and agree on the payment and how the money '
        'is exchanged outside the app.');
    final ar = translationsOf('ar')
        as Map<String, dynamic>;
    // the words are the server's (admin-editable): the test asks that the key is translated, never what the Arabic says
    expect(ar[AgencyStrings.noDataAvailable],
        isA<String>().having((t) => t.trim(), 'text', isNotEmpty),
        reason: 'the empty-state title has an Arabic text on the server');
    expect(ar[AgencyStrings.noDataAvailable], isNot(AgencyStrings.noDataAvailable));
  });
}
