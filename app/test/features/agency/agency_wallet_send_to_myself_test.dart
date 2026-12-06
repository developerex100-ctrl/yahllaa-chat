import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_shared_widgets.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/withdraw_screen.dart';

/// Owner 11-21: «الوكالة وكالة المضيفين نفسها برضو نفس القصة، يقدر يعمل تحويل ويقدر يعمل سحب» - the agency wallet (WithdrawScreen, the
/// wallet icon of the agency manager's header) sends to its owner too, as the host's dollars and the BD wallet do. The send is the agency
/// wallet's own call (`agencies/charge_dollar_for_owner`, type user, his own id: the server prices it SELF and cuts the agency wallet only),
/// never the host's personal one (`agencies/charge_to`); the amount is checked against the agency's balance, not his personal dollars.

class _Factory implements DioFactory {
  _Factory(this._dio);
  final Dio _dio;

  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParameters,
          Options? options,
          Map<String, dynamic>? headers,
          bool forceRefresh = false,
          Duration? cacheDuration,
          ProgressCallback? onSendProgress,
          CancelToken? cancelToken}) =>
      _dio.get(path, queryParameters: queryParameters, options: options);

  @override
  Future<Response<dynamic>> post(String path,
          {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      _dio.post(path, data: data, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server: the charge rates (his personal balance is [personalUsd]), the agency's details (its wallet holds [agencyUsd]), the agency's
/// charge, and an empty list for anything else. [calls] keeps each call's path and body.
class _Server implements HttpClientAdapter {
  _Server({this.selfEnabled = true, this.personalUsd = 5, this.agencyUsd = 100, this.agencyFails = false});

  /// The agency's details answer 500 while true.
  bool agencyFails;

  final bool selfEnabled;
  final double personalUsd;
  final double agencyUsd;
  final calls = <(String, Object?)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.uri.path;
    calls.add((path, options.data));
    final Object body;
    if (path.endsWith('agencies/charge-rates')) {
      body = {
        'message': '',
        'data': {
          'rates': {'self': 3000, 'user': 7000, 'agency': 9000},
          'enabled': {'self': selfEnabled, 'user': true, 'agency': true},
          'minimums': {'self': 1, 'user': 1, 'agency': 1},
          'balance_usd': personalUsd,
        },
      };
    } else if (path.contains('agencies/details/')) {
      if (agencyFails) {
        return ResponseBody.fromString(jsonEncode({'message': 'Server Error'}), 500, headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        });
      }
      body = {'message': '', 'data': {'wallet_balance': agencyUsd}};
    } else if (path.endsWith('search-user-agency')) {
      body = {
        'message': '',
        'data': {
          'user': [
            {'id': 88, 'uid': '500088', 'name': 'Sara User', 'image': ''},
          ],
          'agency': <dynamic>[],
        },
      };
    } else if (path.endsWith('agencies/charge_dollar_for_owner')) {
      body = {'message': 'Your recharge was successful', 'data': {'coins': '0', 'usd': '60'}};
    } else {
      body = {'message': '', 'data': <dynamic>[]};
    }
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Me extends FetchUserDataBloc {
  _Me() : super(_NoMyData(), _NoUserData()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: MyDataModel.fromJson({'id': 77, 'name': 'Omar Owner', 'uid': '500077', 'agency': {'id': 12, 'name': 'Nile'}})));
  }
}

class _NoMyData implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoUserData implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Server server;

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('agency_wallet_self_hive').path));

  Future<void> install(_Server s) async {
    server = s;
    await di.reset();
    di.registerSingleton<DioFactory>(_Factory(Dio()..httpClientAdapter = s));
    AgencyModule().registerDependencies(di);
    di.registerSingleton<FetchUserDataBloc>(_Me());
  }

  setUp(() {
    // a client whose public ID is not the account id: the dialog shows the public one, the server is sent the account id
    Places.register(publicIdPlace, PlaceEntry(id: 'public_id', data: {'identity': (UserExtras _) => '500077'}));
  });

  tearDown(() async {
    Places.clearPlace(publicIdPlace);
    await di.reset();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// The agency wallet over a first page, as the header's icon opens it; the agency's details are read, as the agency page reads them.
  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WithdrawScreen(isMySalary: false))),
                child: const Text('agency page'),
              ),
            ),
          ),
        ),
      ),
    ));
    di<InformationAgencyBloc>().add(InformationAgencyEvent(month: '11', year: '2026', agencyId: '12'));
    await t.tap(find.text('agency page'));
    await settle(t);
    t.takeException();
  }

  Finder send() => find.byWidgetPredicate((w) => w is WalletActionButton && w.label == StringManager.send);

  Future<void> openSend(WidgetTester t) async {
    await t.tap(send());
    await settle(t);
  }

  List<(String, Object?)> chargeCalls() => server.calls.where((c) => c.$1.contains('charge_dollar_for_owner') || c.$1.contains('charge_to')).toList();

  testWidgets('Send offers himself, as the host wallet does', (t) async {
    await install(_Server());
    await open(t);
    await openSend(t);
    expect(find.text(AgencyStrings.sendToMyself), findsOneWidget);
    expect(find.text(AgencyStrings.sendToUser), findsOneWidget);
    expect(find.text(AgencyStrings.sendToShippingAgent), findsOneWidget);
  });

  testWidgets('the panel switched the send to oneself off: the agency wallet does not offer it either', (t) async {
    await install(_Server(selfEnabled: false));
    await open(t);
    await openSend(t);
    expect(find.text(AgencyStrings.sendToMyself), findsNothing);
    expect(find.text(AgencyStrings.sendToUser), findsOneWidget);
  });

  testWidgets('to himself: the agency\'s own call with his id, checked against the agency\'s balance; the wallet page stays', (t) async {
    // 40 is over his personal 5 dollars and under the agency's 100: only the agency's balance lets it through
    await install(_Server(personalUsd: 5, agencyUsd: 100));
    await open(t);
    await openSend(t);
    await t.tap(find.text(AgencyStrings.sendToMyself));
    await settle(t);
    expect(find.text('Omar Owner'), findsOneWidget, reason: 'the dialog names him: no search step');

    await t.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), '40');
    await t.pump();
    // Khaled 11-21: the figures in full with grouping, the dollar sign before the figure
    expect(find.descendant(of: find.byType(Dialog), matching: find.text('${AppBidi.lri}\$100${AppBidi.pdi}')), findsOneWidget, reason: 'the agency balance, "\$100"');
    expect(find.text(AgencyStrings.coinsPreviewLabel.tr(namedArgs: {'coins': '${AppBidi.lri}120,000${AppBidi.pdi}'})), findsOneWidget);
    await t.tap(find.text(AgencyStrings.transfer));
    await settle(t);
    expect(chargeCalls(), isEmpty, reason: 'nothing is sent before the confirmation');
    expect(find.text(AgencyStrings.confirmSelfTransferMessage.tr(namedArgs: {'amount': '${AppBidi.lri}\$40${AppBidi.pdi}', 'coins': '${AppBidi.lri}120,000${AppBidi.pdi}'})), findsOneWidget,
        reason: 'the confirmation is the send to oneself, at the self rate (3000 a dollar), not the user rate (7000)');
    final logReads = server.calls.where((c) => c.$1.contains('agency-wallet-log')).length;
    await t.tap(find.text(StringManager.confirm));
    await settle(t);

    final charges = chargeCalls();
    expect(charges.length, 1);
    expect(charges.single.$1, endsWith('agencies/charge_dollar_for_owner'), reason: 'the agency wallet\'s call, never the host\'s agencies/charge_to');
    final body = charges.single.$2 as Map;
    expect({'id': body['id'], 'type': body['type'], 'amount': body['amount']}, {'id': '77', 'type': 'user', 'amount': '40'});
    expect(server.calls.where((c) => c.$1.contains('agency-wallet-log')).length, logReads + 1, reason: 'the success reads the agency record again');
    // past any route transition: a wallet that was closed is gone from the tree by now
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(WithdrawScreen), findsOneWidget, reason: 'the success brings him back to the agency wallet, it does not close it');
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('to himself over the agency\'s balance: refused in the app, nothing sent', (t) async {
    await install(_Server(personalUsd: 500, agencyUsd: 10));
    await open(t);
    await openSend(t);
    await t.tap(find.text(AgencyStrings.sendToMyself));
    await settle(t);
    await t.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), '40');
    await t.tap(find.text(AgencyStrings.transfer));
    await settle(t);
    expect(find.text(StringManager.confirm), findsNothing, reason: 'his personal 500 dollars are not the agency\'s 10');
    expect(chargeCalls(), isEmpty);
  });

  /// A 375 x 812 phone, the app's design size: the search row's name has room (on the test's 800 x 600 window it had 5.7 pixels).
  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(1125, 2436);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  /// Send to a user from the agency wallet: his ID, the one user the search finds, Transfer, [usd] in the amount dialog, and its Transfer.
  Future<void> sendToUser(WidgetTester t, String usd) async {
    await openSend(t);
    expect(t.view.physicalSize / t.view.devicePixelRatio, const Size(375, 812), reason: 'the search row is laid out on a phone');
    await t.tap(find.text(AgencyStrings.sendToUser));
    await settle(t);
    // the sheet keeps the agency search and the user search in one stack; the user one is the one on screen
    await t.enterText(find.byType(TextField).last, '500088');
    await t.pump(const Duration(milliseconds: 600));
    await settle(t);
    expect(find.text('Sara User'), findsOneWidget, reason: 'the search found the user');
    await t.tap(find.text(AgencyStrings.transfer));
    await settle(t);
    await t.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), usd);
    await t.pump();
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text(AgencyStrings.transfer)));
    await settle(t);
  }

  // Loay 11-21: the send to a user (and to a shipping agent: the same sheet) is checked against the agency's balance too, never his personal
  // dollars; with the sheet's balance gone, the dialog would read charge-rates balance_usd, his own.
  testWidgets('to a user over the agency\'s balance: refused in the app even with his personal dollars enough, nothing sent', (t) async {
    phone(t);
    await install(_Server(personalUsd: 500, agencyUsd: 10));
    await open(t);
    await sendToUser(t, '40');
    expect(find.text(StringManager.confirm), findsNothing, reason: 'his personal 500 dollars are not the agency\'s 10');
    expect(chargeCalls(), isEmpty);
  });

  testWidgets('to a user within the agency\'s balance though over his personal dollars: the agency\'s own call', (t) async {
    phone(t);
    await install(_Server(personalUsd: 5, agencyUsd: 100));
    await open(t);
    await sendToUser(t, '40');
    expect(find.text(StringManager.confirm), findsOneWidget, reason: 'the agency\'s 100 lets 40 through, his personal 5 does not count');
    await t.tap(find.text(StringManager.confirm));
    await settle(t);

    final charges = chargeCalls();
    expect(charges.length, 1);
    expect(charges.single.$1, endsWith('agencies/charge_dollar_for_owner'), reason: 'the agency wallet\'s call, never the host\'s agencies/charge_to');
    final body = charges.single.$2 as Map;
    expect({'type': body['type'], 'amount': body['amount']}, {'type': 'user', 'amount': '40'});
  });

  // Khaled 11-21: the agency wallet's warning was white on orange (about 2.3:1) and its Record a grey pill; both read 4.5:1 in both looks now,
  // in the theme's own colours.
  for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('the warning and Record read 4.5:1 (${theme.name})', (t) async {
      AppThemeMode.setForTest(theme);
      ConstantsManager.colorsNotifier.value++;
      addTearDown(() => AppThemeMode.setForTest(null));
      await install(_Server());
      await open(t);

      final banner = t.widget<Container>(find.byKey(WithdrawScreen.warningKey));
      final bannerFill = (banner.decoration! as BoxDecoration).color!;
      final warning = t.widget<Text>(find.descendant(of: find.byKey(WithdrawScreen.warningKey), matching: find.byType(Text))).style!.color!;
      final mark = t.widget<Icon>(find.descendant(of: find.byKey(WithdrawScreen.warningKey), matching: find.byType(Icon))).color!;
      expect(bannerFill.a, 1.0, reason: 'the wash is painted opaque: the contrast is measured on what is on the screen');
      expect(ColorManager.contrastRatio(warning, bannerFill), greaterThanOrEqualTo(4.5), reason: 'the warning\'s words');
      expect(ColorManager.contrastRatio(mark, bannerFill), greaterThanOrEqualTo(3), reason: 'the warning\'s mark');
      expect(banner.decoration, isNot(predicate((d) => d is BoxDecoration && d.color == AppRole.orange)), reason: 'not the fixed orange');

      final record = t.widget<Text>(find.descendant(of: find.byKey(WithdrawScreen.recordKey), matching: find.byType(Text))).style!.color!;
      final pill = t.widget<Container>(find.descendant(of: find.byKey(WithdrawScreen.recordKey), matching: find.byType(Container)).first);
      // the pill's own fill, laid over the balance card (none: the card itself)
      final pillFill = (pill.decoration! as BoxDecoration).color ?? ColorManager.surfaceCardColor;
      expect(ColorManager.contrastRatio(record, Color.alphaBlend(pillFill, ColorManager.surfaceCardColor)), greaterThanOrEqualTo(4.5), reason: 'Record on its pill');
    });
  }

  // Coordinator 11-21 on the owner's rule (each wallet is its own balance): the amount dialog used to fall back to his personal dollars
  // (charge-rates balance_usd) while the agency's balance had not come.
  testWidgets('the agency\'s balance has not come: no send opens on his personal dollars; he is told, and it is asked again', (t) async {
    final s = _Server(personalUsd: 500, agencyUsd: 100, agencyFails: true);
    await install(s);
    await open(t);
    final detailsReads = s.calls.where((c) => c.$1.contains('agencies/details/')).length;

    await openSend(t);
    expect(find.text(AgencyStrings.sendToMyself), findsNothing, reason: 'no send sheet: every send would be checked against his personal 500');
    expect(find.text(AgencyStrings.sendToUser), findsNothing);
    expect(find.text(StringManager.couldNotLoad), findsOneWidget);
    expect(s.calls.where((c) => c.$1.contains('agencies/details/')).length, detailsReads + 1, reason: 'the agency\'s balance is asked again');

    s.agencyFails = false;
    await openSend(t);
    await t.pump(const Duration(seconds: 5));
    await openSend(t);
    expect(find.text(AgencyStrings.sendToMyself), findsOneWidget, reason: 'once the agency\'s balance is there, the send opens');
    expect(chargeCalls(), isEmpty);
  });
}
