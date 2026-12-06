// The host's dollars are the agencies feature's (owner, 2026-11-14): the wallet holds coins and the user diamonds for everyone (a user, a host,
// the owner of a host agency, a BD), and the host's dollars, with Send (to himself as coins, to a user, to a charge agency) and Withdraw, are in
// his agency page. The owner of an agency and the BD keep theirs in their own pages; a host who left his agency has none until he joins another.
// The wallet, the agencies, the BD and the withdrawal add-on are the real modules over the fake server of the wallet walks; the server lists a
// kind of account to withdraw from in every case (what `GET withdrawal/kinds` answered the owner), so only the pages decide what shows.
// Pictures in `goldens/` (400x900 at ratio 1): English keys in light unless the name says dark; the `_ar` ones are Arabic right to left in the
// server's words, read from the backend checkout named by I18N_SERVER_REPO (skipped when it is unset). Make or renew them with:
// I18N_SERVER_REPO=<backend> flutter test test/features/agency/agency_dollars_in_agency_page_test.dart --update-goldens
import 'dart:async' show Completer, unawaited;
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show MyDataModel, AppScaffold, StringManager, ColorManager, AppRole;
import 'package:general/src/features/agency/agency_assets.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'package:general/src/features/agency/agency_withdrawal_door.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/agency_manager_screen/view/agency_manager_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/agency_member_screen/components/monthly_data.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/widgets/monthly_data_item_widget.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/manager_charge_to/charge_to_bloc.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/dollars_view.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_log_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_shared_widgets.dart';
import 'package:general/src/features/bd/bd_module.dart';
import 'package:general/src/features/bd/bd_routes.dart';
import 'package:general/src/features/bd/presentation/bd_wallet_screen.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';
import 'package:general/src/features/withdrawal/withdrawal_module.dart';
import 'package:get_it/get_it.dart';

import '../../support/golden_fonts.dart';
import '../wallet/wallet_walk_harness.dart';
import '../wallet/wallet_walk_test.dart' show myStore;

/// `GET withdrawal/kinds` listing [keys] (the shape of WithdrawalController::kinds).
Map<String, Object?> _kindsOf(List<String> keys) => {
      'kinds': [
        for (final key in keys)
          {'key': key, 'label': 'The $key account', 'currency': 'usd', 'currency_label': 'Dollar', 'decimals': 2, 'available': '12.50', 'units_per_dollar': '1'},
      ],
      'window': {'open': true, 'from': 1, 'to': 31},
    };

/// Who the user is: the roles the server gives (`user_types`, a ladder of `type_user`) and the kinds of account `GET withdrawal/kinds` lists
/// for him. Since dd70315645 the server lists `host` for a member hosting in an agency now, whatever else he is; the app reads only that.
const Map<String, ({List<int> types, List<String> kinds})> _people = {
  'user': (types: [0], kinds: []),
  'host': (types: [1], kinds: ['host']),
  'agency_owner': (types: [1, 2], kinds: ['host_agency']),
  'bd': (types: [1, 2, 4], kinds: ['bd']),
  'agency_owner_hosting': (types: [1, 2], kinds: ['host', 'host_agency']),
  'host_with_charge_agency': (types: [1, 2, 3], kinds: ['host', 'shipping_agency']),
  'charge_agency_owner': (types: [1, 2, 3], kinds: ['shipping_agency']),
  'host_who_left': (types: [0], kinds: []),
  'bd_hosting': (types: [1, 2, 4], kinds: ['host', 'bd']),
};

/// Signs in as [who] and has the server list his kinds.
void _be(String who) {
  final person = _people[who]!;
  _signIn(person.types);
  answers['GET /withdrawal/kinds'] = _kindsOf(person.kinds);
}

/// `POST agencies/host-reports` as the server answers it (AgencyService: mic time is `HH:MM:SS`).
const Map<String, Object?> _report = {
  'diamonds': '4321',
  'window_diamonds': '4321',
  'live_minutes': '02:15:30',
  'window_live_minutes': '02:15:30',
  'target_period': 'monthly',
};

void _signIn(List<int> userTypes) {
  MyDataModel.getInstance().clearInstance();
  MyDataModel.fromJson({
    'id': 3,
    'name': 'Sara',
    'uid': '1234567',
    'bio': '',
    'profile': const {'joined_at': '2026-01-02'},
    'user_types': userTypes,
  });
}

void _install() {
  final di = GetIt.instance;
  AgencyModule().registerDependencies(di);
  BdModule().registerDependencies(di);
  WithdrawalModule().registerDependencies(di);
}

Finder _button(String label) => find.byWidgetPredicate((w) => w is WalletActionButton && w.label == label);

/// Every picture on the frame decoded (they decode on real time, not on the test clock), so a golden never depends on which test ran first.
Future<void> _pictures(WidgetTester tester) async {
  final context = tester.element(find.byType(MaterialApp).first);
  for (var round = 0; round < 2; round++) {
    final providers = {
      for (final asset in [WalletAssets.coin, WalletAssets.refreshIcon, AgencyAssets.sendIcon, AgencyAssets.agencyWallet, AgencyAssets.dollar1])
        AssetImage(asset),
      for (final image in tester.widgetList<Image>(find.byType(Image))) image.image,
    };
    await tester.runAsync(() => Future.wait([for (final p in providers) precacheImage(p, context, onError: (_, __) {})]));
    await tester.pump();
  }
}

/// The server's Arabic for the app: every Modules/*/Resources/i18n/app/ar.json and database/i18n/app/ar.json of the checkout (null without one).
final String? _server = Platform.environment['I18N_SERVER_REPO'];

Map<String, dynamic>? _serverArabic() {
  final root = _server;
  if (root == null || root.isEmpty) return null;
  final words = <String, dynamic>{};
  final modules = Directory('$root/Modules');
  final files = [
    File('$root/database/i18n/app/ar.json'),
    if (modules.existsSync())
      for (final m in modules.listSync().whereType<Directory>()) File('${m.path}/Resources/i18n/app/ar.json'),
  ];
  for (final f in files.where((f) => f.existsSync())) {
    words.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  }
  return words;
}

/// The host center of the agency page (the tab every member opens on), as the page draws it.
Future<void> _pumpHostCenter(WidgetTester tester, {bool dark = false, bool rtl = false, double textScale = 1}) async {
  await pumpWalk(tester, const AppScaffold(showAppBar: false, body: FirstTabManagerScreen()), ratio: 1, dark: dark, rtl: rtl, textScale: textScale);
  await settle(tester);
  await _pictures(tester);
  tester.takeException();
}

void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    walkArabic = _serverArabic();
  });
  tearDownAll(() => walkArabic = null);

  setUp(() {
    walkSetUp();
    answers['GET /my-store'] = {
      'my_store': {...(myStore()['my_store']! as Map<String, Object?>), 'user_usd': '12.50'},
    };
    answers['GET /withdrawal/kinds'] = _kindsOf(const ['host']);
    answers['POST /agencies/host-reports'] = _report;
    answers['GET /wallets/user-diamonds'] = {'balance': 250, 'diamonds_per_coin': 10};
    answers['GET /wallets/user-diamonds/log'] = pagedEnvelope(const []);
  });
  tearDown(() async {
    MyDataModel.getInstance().clearInstance();
    await walkTearDown();
  });

  test('the agencies put no tab in the wallet, and the withdrawal puts nothing in its coins tab', () {
    _install();
    expect(Places.entries('wallet.tab').map((e) => e.id), ['user_diamond']);
    expect(Places.entries('wallet.coin_section').map((e) => e.id), isNot(contains('withdrawal')));
  });

  test('the agency pages read the door the withdrawal add-on puts', () {
    _install();
    expect(Places.entry(withdrawalDoorPlace, 'withdrawal'), isNotNull);
    expect(AgencyWithdrawalDoor.open, isTrue, reason: "the host's dollars and the agency wallet draw their Withdraw button from this door");
  });

  testWidgets('the BD wallet reads the same door', (tester) async {
    _install();
    // under the app's ScreenUtilInit, as the app opens it: without one the page's .w sizes threw ScreenUtil's LateInitializationError, a
    // takeException hid it, and any real error of the page would have been hidden with it
    await tester.pumpWidget(ScreenUtilInit(designSize: walkPhone, builder: (_, __) => const MaterialApp(home: SizedBox())));
    final wallet = BdModule().generateRoute(const RouteSettings(name: BdRoutes.wallet));
    expect(wallet, isNotNull);
    unawaited(tester.state<NavigatorState>(find.byType(Navigator)).push(wallet!));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull, reason: 'the BD wallet page builds with nothing thrown');
    expect(tester.widget<BdWalletScreen>(find.byType(BdWalletScreen)).openWithdrawal, isNotNull);
  });

  for (final role in ['user', 'host', 'agency_owner', 'bd']) {
    testWidgets('the wallet of $role: coins and the user diamonds, nothing of dollars or withdrawing', (tester) async {
      _be(role);
      _install();
      await pumpWalk(tester, const CoinsScreen(), ratio: 1);
      await settle(tester);
      await _pictures(tester);
      tester.takeException();

      expect(find.text('My Coins'), findsWidgets);
      expect(find.text('Diamonds'), findsOneWidget, reason: 'one diamonds tab: the user diamonds');
      expect(find.text('Diamond'), findsNothing, reason: "the host's diamonds are not the wallet's");
      expect(find.text(AgencyStrings.profits), findsNothing);
      expect(find.byKey(const ValueKey('wallet_coin_section_withdrawal')), findsNothing);
      expect(find.text('Withdraw'), findsNothing);
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/wallet_$role.png'));
    });
  }

  testWidgets('a host: his agency page has his dollars, Send (with Send to Myself, the coins) and Withdraw on his earnings', (tester) async {
    _be('host');
    _install();
    await _pumpHostCenter(tester);

    expect(find.byType(DollarsView), findsOneWidget);
    expect(tester.widget<Text>(find.descendant(of: find.byKey(DollarsView.amountKey), matching: find.byType(Text))).data, '\u2066\$12.5\u2069',
        reason: 'Khaled 11-21: \$12.5 with no space, one left-to-right piece in either direction');
    expect(_button(AgencyStrings.withdraw), findsOneWidget);
    expect(find.text('4,321'), findsWidgets, reason: "the host's diamonds stay in his agency page, grouped (AppNum.full, owner 11-16)");
    await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/agency_page_host.png'));
    // a golden that does not match is a pending exception of the test: the takeException after the tap below swallowed it (this picture
    // passed against any image until 11-21), so it is read here, before anything else may throw
    expect(tester.takeException(), isNull, reason: 'the picture matches goldens/agency_page_host.png');

    await tester.tap(_button(AgencyStrings.withdraw));
    await settle(tester);
    tester.takeException();
    expect(pushed, contains('/withdrawal'));
  });

  testWidgets("a host's Send offers the coins for himself", (tester) async {
    _be('host');
    _install();
    await _pumpHostCenter(tester);
    await tester.tap(_button(StringManager.send));
    await settle(tester);
    tester.takeException();
    expect(find.text(AgencyStrings.sendToMyself), findsOneWidget);
  });

  for (final role in ['agency_owner', 'bd', 'user', 'charge_agency_owner', 'host_who_left']) {
    testWidgets('$role (the server lists no host kind): no dollars in the host center', (tester) async {
      _be(role);
      _install();
      await _pumpHostCenter(tester);
      expect(find.byType(DollarsView), findsNothing);
      expect(_button(AgencyStrings.withdraw), findsNothing);
    });
  }

  group('the pictures Khaled measures', () {
    final arabic = _server?.isNotEmpty ?? false;

    testWidgets('the host center, dark', (tester) async {
      _be('host');
      _install();
      await _pumpHostCenter(tester, dark: true);
      expect(find.byType(DollarsView), findsOneWidget);
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/agency_page_host_dark.png'));
    });

    testWidgets('the host center, Arabic right to left', (tester) async {
      _be('host');
      _install();
      await _pumpHostCenter(tester, rtl: true);
      expect(find.text('رصيد الدولارات'), findsOneWidget, reason: 'the card title from the server (Modules/AgencyApp ar.json "Dollars balance")');
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/agency_page_host_ar.png'));
    }, skip: !arabic);

    testWidgets('a host with no dollars yet: 0, and Send and Withdraw still there; no mic time yet is 00:00:00', (tester) async {
      answers['GET /my-store'] = {
        'my_store': {...(myStore()['my_store']! as Map<String, Object?>), 'user_usd': '0'},
      };
      answers['POST /agencies/host-reports'] = {'diamonds': '0', 'window_diamonds': '0', 'target_period': 'monthly'};
      _be('host');
      _install();
      await _pumpHostCenter(tester);
      expect(tester.widget<Text>(find.descendant(of: find.byKey(DollarsView.amountKey), matching: find.byType(Text))).data, '\u2066\$0\u2069');
      expect(_button(AgencyStrings.withdraw), findsOneWidget);
      expect(find.text('00:00:00'), findsOneWidget, reason: 'a report with no mic time shows a zero in the form of the feature');
      // Khaled 11-21: the target earnings read "$0" as the dollars card, the sign before the figure (it read "0$")
      expect(find.descendant(of: find.byType(MonthlyData), matching: find.text('\u2066\$0\u2069')), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d\$')), findsNothing, reason: 'no dollar sign after a figure anywhere on the page');
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/agency_page_host_zero.png'));
    });

    testWidgets('a host who left his agency (no host kind): no dollars card', (tester) async {
      _be('host_who_left');
      _install();
      await _pumpHostCenter(tester);
      expect(find.byType(DollarsView), findsNothing);
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/agency_page_host_left.png'));
    });

    testWidgets("the wallet's one diamonds tab, the user diamonds", (tester) async {
      _be('host');
      _install();
      await pumpWalk(tester, const CoinsScreen(), ratio: 1);
      await settle(tester);
      await tester.tap(find.text('Diamonds'));
      await settle(tester);
      await _pictures(tester);
      tester.takeException();
      expect(find.text('250'), findsWidgets, reason: 'the balance of GET wallets/user-diamonds');
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/wallet_diamonds_tab.png'));
    });

    testWidgets('the wallet, Arabic right to left', (tester) async {
      _be('user');
      _install();
      await pumpWalk(tester, const CoinsScreen(), ratio: 1, rtl: true);
      await settle(tester);
      await _pictures(tester);
      tester.takeException();
      await expectLater(find.byKey(shotKey), matchesGoldenFile('goldens/wallet_user_ar.png'));
    }, skip: !arabic);
  });

  for (final identity in walletIdentities) {
    for (final dark in [false, true]) {
      testWidgets('Send is the accent with its ink, and reads at 4.5:1 or more: $identity ${dark ? 'dark' : 'light'}', (tester) async {
        installIdentity(identity);
        _be('host');
        _install();
        await _pumpHostCenter(tester, dark: dark);
        final send = find.descendant(of: _button(StringManager.send), matching: find.byType(Container)).first;
        final fill = ((tester.widget<Container>(send).decoration as BoxDecoration?)?.color)!;
        final label = tester.widget<Text>(find.descendant(of: _button(StringManager.send), matching: find.byType(Text))).style!.color!;
        final icon = tester.widget<Image>(find.descendant(of: _button(StringManager.send), matching: find.byType(Image))).color!;
        expect(fill, AppRole.accent, reason: 'owner 2026-11-04: a main button is never a warm hue');
        expect(label, AppRole.onAccent);
        expect(ColorManager.contrastRatio(label, fill), greaterThanOrEqualTo(4.5));
        expect(icon, label, reason: 'the icon is drawn in the ink of the label');
      });
    }
  }

  testWidgets('the two cards of the first row of Monthly Data are one height, and mic time is the report\'s', (tester) async {
    _be('host');
    _install();
    await _pumpHostCenter(tester);
    final cards = find.byType(MonthlyDataItemWidget);
    expect(tester.getSize(cards.at(0)).height, tester.getSize(cards.at(1)).height);
    expect(find.text('02:15:30'), findsOneWidget);

    // big type: "Target Earnings" takes two lines and "Received Gifts" one; the row still keeps one height
    await _pumpHostCenter(tester, textScale: 1.4);
    final title = tester.getSize(find.text(AgencyStrings.targetEarnings)).height;
    final other = tester.getSize(find.text(AgencyStrings.receivedGifts)).height;
    expect(title, greaterThan(other), reason: 'the setup: the earnings title wraps');
    expect(tester.getSize(cards.at(0)).height, tester.getSize(cards.at(1)).height);
  });

  for (final identity in walletIdentities) {
    for (final dark in [false, true]) {
      testWidgets('the "?" mark of the target earnings card reads on its card at 3:1 or more: $identity ${dark ? 'dark' : 'light'}', (tester) async {
        installIdentity(identity);
        _be('host');
        _install();
        await _pumpHostCenter(tester, dark: dark);
        final mark = tester.widget<Image>(find.byKey(MonthlyData.explainKey)).color!;
        expect(ColorManager.contrastRatio(mark, AppRole.surface), greaterThanOrEqualTo(3));
      });
    }
  }

  for (final role in ['host', 'agency_owner_hosting', 'host_with_charge_agency', 'bd_hosting']) {
    testWidgets('$role (the server lists the host kind): the dollars card, whatever his other roles', (tester) async {
      _be(role);
      _install();
      await _pumpHostCenter(tester);
      expect(find.byType(DollarsView), findsOneWidget);
    });
  }

  testWidgets('the server refuses GET withdrawal/kinds: no card, and nothing thrown', (tester) async {
    _be('host');
    answers['GET /withdrawal/kinds'] = jsonEncode({'success': false, 'message': 'down', 'data': null});
    _install();
    // pumped here, not through _pumpHostCenter: that one takes the exceptions away
    await pumpWalk(tester, const AppScaffold(showAppBar: false, body: FirstTabManagerScreen()), ratio: 1);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(DollarsView), findsNothing);
  });

  testWidgets('while the server has not said yet, no card (it is not drawn and then taken back)', (tester) async {
    _be('host');
    AgencyModule().registerDependencies(GetIt.instance);
    final asked = Completer<List<String>>();
    Places.register(withdrawalDoorPlace, PlaceEntry(id: 'withdrawal', data: {'load': () async {}, 'kinds': () => asked.future}));
    await _pumpHostCenter(tester);
    expect(find.byType(DollarsView), findsNothing);
    asked.complete(const ['host']);
    await settle(tester);
    tester.takeException();
    expect(find.byType(DollarsView), findsOneWidget);
  });

  testWidgets('without the withdrawal add-on there is no word on the host kind, and no card', (tester) async {
    _be('host');
    AgencyModule().registerDependencies(GetIt.instance);
    await _pumpHostCenter(tester);
    expect(find.byType(DollarsView), findsNothing);
  });

  testWidgets('a balance the wallet does not know yet is a dash, never a zero', (tester) async {
    answers['GET /my-store'] = jsonEncode({'success': false, 'message': 'down', 'data': null});
    _be('host');
    _install();
    await _pumpHostCenter(tester);
    expect(tester.widget<Text>(find.descendant(of: find.byKey(DollarsView.amountKey), matching: find.byType(Text))).data, '—');
  });

  testWidgets('Record opens the whole record of the dollars', (tester) async {
    answers['GET /agencies/wallet-log'] = pagedEnvelope(const []);
    _be('host');
    _install();
    await _pumpHostCenter(tester);
    await tester.tap(find.byKey(DollarsView.recordKey));
    await settle(tester);
    tester.takeException();
    expect(find.byType(WalletLogScreen), findsOneWidget);
  });

  testWidgets('a transfer that went through closes the sheets over the page and stops on the agency page, not on the first page', (tester) async {
    answers['POST /agencies/charge_to'] = const <String, Object?>{};
    _be('host');
    _install();
    // the agency page is not the first page of the app: something is under it
    await pumpWalk(tester, const AppScaffold(showAppBar: false, body: Text('home')), ratio: 1);
    unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const AppScaffold(showAppBar: false, body: FirstTabManagerScreen()))));
    await settle(tester);
    unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('a send sheet')))));
    await settle(tester);
    expect(find.text('a send sheet'), findsOneWidget);

    final page = tester.element(find.byType(DollarsView, skipOffstage: false));
    GetIt.instance<ChargeToBloc>().add(SendCharge(uId: '9', type: 'user', usd: '1', context: page));
    await settle(tester);
    tester.takeException();

    expect(find.text('a send sheet'), findsNothing);
    expect(find.byType(DollarsView), findsOneWidget, reason: 'back on the agency page');
    expect(find.text('home'), findsNothing, reason: 'the page under the agency page is not reached');
  });
}
