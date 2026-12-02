import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:general/src/features/wallet/presentation/components/coins_tab_bar.dart';
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/ui/theme_header.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';

import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show myStore;

/// The wallet draws no colour of its own, and the coins page is not a "yellow page": its header is the panel's bar and its refresh icon
/// the secondary text, whatever hue the buyer chose. A hue stays only where it IS the information (the coin picture, a credit or a
/// debit). No feature colours it either (owner decision 2026-11-24): under a named theme the header is that theme's gradient and ink.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
    walkTearDown();
  });

  Future<void> pump(WidgetTester tester, {required bool dark, int? index}) async {
    answers['GET /my-store'] = myStore();
    await pumpWalk(tester, CoinsScreen(index: index), dark: dark);
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  /// The band under the bar that holds the tab strip: the container whose bottom corners are rounded and whose top ones are not.
  Container band(WidgetTester tester) => tester.widgetList<Container>(find.byType(Container)).firstWhere((c) {
        final d = c.decoration;
        if (d is! BoxDecoration || d.borderRadius is! BorderRadius) return false;
        final r = d.borderRadius! as BorderRadius;
        return r.topLeft == Radius.zero && r.bottomLeft != Radius.zero;
      });

  Color? inkOf(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style?.color;

  Finder refreshIcon() => find.byWidgetPredicate(
      (w) => w is Image && w.image is ExactAssetImage && (w.image as ExactAssetImage).assetName == WalletAssets.refreshIcon);

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: the coins header is the panel bar and its title the on-bar ink; the wallet always has two tabs, so the strip shows', (tester) async {
      await pump(tester, dark: dark);

      expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, AppRole.bar);
      expect((band(tester).decoration! as BoxDecoration).color, ColorManager.scaffoldBg, reason: 'with the strip, the band under the bar is the page colour and the bar keeps the panel bar');
      expect(inkOf(tester, 'Wallet'), AppRole.onBar);
      expect(find.byType(TabBar), findsOneWidget, reason: "coins and the wallet's own diamonds tab: the strip is always there");
      expect(AppRole.bar, isNot(AppRole.amber), reason: 'the panel bar, not the coins yellow');
    });

    testWidgets('$look: the balance card has the kit border and the record button a history mark, no chevron and no typed > (Khaled 2026-11-21)', (tester) async {
      await pump(tester, dark: dark);

      final card = tester.widgetList<Container>(find.byType(Container)).firstWhere((c) {
        final d = c.decoration;
        return d is BoxDecoration && d.color == ColorManager.surfaceCardColor && d.border != null;
      });
      expect(((card.decoration! as BoxDecoration).border! as Border).top.color, ColorManager.cardBorderColor);
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.byType(ForwardChevron), findsNothing);
      expect(find.textContaining('>'), findsNothing);
    });

    testWidgets('$look: with a feature tab the strip is the kit underline on the page colour, in the panel accent', (tester) async {
      Places.register(
        'wallet.tab',
        PlaceEntry(id: 'plain', order: 100, data: {'titleKey': 'Plain', 'builder': (BuildContext _) => const Text('plain body')}),
      );
      await pump(tester, dark: dark);
      await shot(tester, 'wallet-with-tab-${dark ? 'dark' : 'light'}');

      final tabs = tester.widget<TabBar>(find.byType(TabBar));
      expect(tabs.indicator, isNot(isA<BoxDecoration>()), reason: 'an underline, not a pill');
      expect(tabs.labelColor, AppRole.accentText);
      expect(tabs.labelColor, isNot(AppRole.onBar));
      final strip = tester.widgetList<Container>(find.byType(Container)).where((c) => c.color == ColorManager.scaffoldBg);
      expect(strip, isNotEmpty, reason: 'the strip sits on the page colour');
    });

    testWidgets('$look: the refresh icon of the coins tab is the secondary text role', (tester) async {
      await pump(tester, dark: dark);

      expect(refreshIcon(), findsOneWidget);
      expect(tester.widget<Image>(refreshIcon()).color, AppRole.textSecondary);
    });

    for (final id in ['mico', 'snapy', 'nuo']) {
      testWidgets('$look: under the $id theme the coins header wears the theme gradient and ink, and a feature tab cannot paint it another colour', (tester) async {
        Places.register(
          'wallet.tab',
          PlaceEntry(id: 'own', order: 100, data: {
            'titleKey': 'Own',
            'builder': (BuildContext _) => const Text('own body'),
            'headerColor': ColorMath.black,
          }),
        );
        Look.apply({themesPalettePoint: id});
        await pump(tester, dark: dark, index: 2);

        final paint = PageHeaderPaint.of(dark ? Brightness.dark : Brightness.light)!;
        expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);
        expect(find.byType(ThemeHeader), findsOneWidget, reason: 'the theme header is painted once behind the page');
        expect(find.byKey(const ValueKey('page_header_fill')), findsNothing, reason: 'the bar paints no second header over it');
        expect(inkOf(tester, 'Wallet'), paint.ink);
      });

      testWidgets('$look: under the $id theme the coins record header wears the theme gradient and ink', (tester) async {
        Look.apply({themesPalettePoint: id});
        await pumpWalk(tester, const CoinsLogScreen(), dark: dark);
        await settle(tester);

        final paint = PageHeaderPaint.of(dark ? Brightness.dark : Brightness.light)!;
        expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);
        expect(find.byType(ThemeHeader), findsOneWidget, reason: 'the theme header is painted once behind the page');
        expect(find.byKey(const ValueKey('page_header_fill')), findsNothing, reason: 'the bar paints no second header over it');
        expect(inkOf(tester, 'Coins record'), paint.ink);
      });
    }
  }

  // the band under the bar of a wallet with no feature tab (no strip) continues the header: the theme's gradient, the panel's bar with no theme
  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';
    for (final id in [null, 'snapy', 'nuo']) {
      testWidgets('$look: the band under the bar with no tab strip is ${id == null ? "the panel bar" : "the $id header gradient"}', (tester) async {
        if (id != null) Look.apply({themesPalettePoint: id});
        answers['GET /my-store'] = myStore();
        await pumpWalk(tester, const _BandHost(), dark: dark);
        await settle(tester);

        final d = band(tester).decoration! as BoxDecoration;
        final paint = id == null ? null : PageHeaderPaint.of(dark ? Brightness.dark : Brightness.light)!;
        final g = paint?.gradient as LinearGradient?;
        if (g == null) {
          expect(d.gradient, isNull);
        } else {
          final got = d.gradient! as LinearGradient;
          // a wash ends in its last colour, a band is the same gradient: the bar's bottom edge goes on into the container with no seam
          expect(got.colors, g.begin == Alignment.topCenter ? [g.colors.last, g.colors.last] : g.colors);
        }
        expect(d.color, paint == null ? AppRole.bar : null);
      });
    }
  }

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: over a page the panel paints the bar is transparent, the ink is the page ink and the selected label still shows', (tester) async {
      late Box<dynamic> box;
      await tester.runAsync(() async {
        box = await Hive.openBox(KeysManager.USER_BOX);
        await box.put(KeysManager.IS_BODY_THEME_ENABLED_KEY, true);
        await box.put(KeysManager.BODY_THEME_TYPE_KEY, 'image');
      });
      addTearDown(() => tester.runAsync(() async {
            await box.clear();
            await box.close();
          }));

      await pump(tester, dark: dark);

      expect(ColorManager.hasBodyThemeDesign, isTrue);
      expect(AppRole.bar.a, 0);
      expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor!.a, 0);
      expect(inkOf(tester, 'Wallet'), AppRole.onBar);
      expect(find.byType(TabBar), findsOneWidget);
    });
  }
}

class _BandHost extends StatefulWidget {
  const _BandHost();

  @override
  State<_BandHost> createState() => _BandHostState();
}

class _BandHostState extends State<_BandHost> with SingleTickerProviderStateMixin {
  late final TabController _c = TabController(length: 1, vsync: this);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: CoinsTabBar(controller: _c));
}
