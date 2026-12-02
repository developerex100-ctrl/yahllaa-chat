import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/web_view/web_view_bridge.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/features/wallet/wallet_module.dart';
import 'package:general/src/features/wallet/wallet_routes.dart';
import 'package:get_it/get_it.dart';

/// A page in a web view (the charge king's bar) says `open_recharge:coins`; the wallet opens its coins page.
void main() {
  const ownBase = 'https://api.example.com/api';
  const ownPage = 'https://api.example.com/events/1';
  late GetIt di;
  late List<String> opened;

  setUp(() {
    di = GetIt.asNewInstance();
    opened = [];
    WebViewBridge.clearCommands();
    AppFeatures.reset();
  });

  tearDown(() {
    WebViewBridge.clearCommands();
    AppFeatures.reset();
  });

  Future<void> mount(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        navigatorKey: navKey,
        home: const SizedBox(),
        onGenerateRoute: (settings) {
          opened.add(settings.name ?? '');
          return MaterialPageRoute(settings: settings, builder: (_) => const Text('page'));
        },
      ));

  testWidgets('open_recharge:coins opens the coins page', (tester) async {
    WalletModule().registerDependencies(di);
    await mount(tester);
    expect(WebViewBridge.run('open_recharge:coins', pageUrl: ownPage, baseUrl: ownBase), isTrue);
    await tester.pumpAndSettle();
    expect(opened, contains(WalletRoutes.coinsPage));
  });

  testWidgets('the page may let the message through to the app', (tester) async {
    WalletModule().registerDependencies(di);
    expect(WebViewBridge.jsCondition('m'), contains("m.startsWith('open_recharge:')"));
  });

  testWidgets('an unknown or empty kind does nothing, without a crash', (tester) async {
    WalletModule().registerDependencies(di);
    await mount(tester);
    for (final message in ['open_recharge:silver', 'open_recharge:', 'open_recharge:coins:x', 'open_recharge:COINS']) {
      WebViewBridge.run(message, pageUrl: ownPage, baseUrl: ownBase);
    }
    await tester.pumpAndSettle();
    expect(opened.where((r) => r == WalletRoutes.coinsPage), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no navigator mounted yet: nothing happens', (tester) async {
    WalletModule().registerDependencies(di);
    expect(() => WebViewBridge.run('open_recharge:coins', pageUrl: ownPage, baseUrl: ownBase), returnsNormally);
  });

  testWidgets('the wallet switch is closed: the page opens nothing', (tester) async {
    WalletModule().registerDependencies(di);
    AppFeatures.applyFromJson({'wallet': {'enabled': false}});
    await mount(tester);
    WebViewBridge.run('open_recharge:coins', pageUrl: ownPage, baseUrl: ownBase);
    await tester.pumpAndSettle();
    expect(opened.where((r) => r == WalletRoutes.coinsPage), isEmpty);
  });

  testWidgets('the wallet is not in the build: the command is not installed', (tester) async {
    await mount(tester);
    expect(WebViewBridge.run('open_recharge:coins', pageUrl: ownPage, baseUrl: ownBase), isFalse);
    expect(WebViewBridge.jsCondition('m'), isNot(contains('open_recharge')));
    expect(opened, isEmpty);
  });
}
