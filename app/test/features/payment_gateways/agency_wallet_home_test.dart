// The home of the charging agency as a wallet (owner 2026-11-18): the balance card with the top-up button inside it, two actions, the figures of a period asked of
// the server, the pencil that opens the agency data, and a frozen agency that can do none of it.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_home.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_strings.dart';

class _Gateway implements AgencyWalletGateway {
  final List<StatsPeriod> asked = [];
  bool fail = false;
  int pendingTopups = 0;
  String transferred = '9000000000000000';

  @override
  Future<AgencyStats> stats(StatsPeriod period) async {
    asked.add(period);
    if (fail) throw Exception('down');
    return AgencyStats(
      transfers: CoinsCount(count: 3, coins: transferred),
      topupsIn: const CoinsCount(count: 1, coins: '5000'),
      pendingTopups: CoinsCount(count: pendingTopups, coins: '30'),
      pendingWithdrawals: const CoinsCount(count: 1, coins: '10'),
      withdrawn: '77',
      series: const [0, 5, 0, 40, 10, 0, 100],
    );
  }

  @override
  Future<List<TopupMethod>> topupMethods() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Uploader implements ReceiptUploader {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(data: const MediaQueryData(size: Size(360, 2600)), child: child),
      ),
    );

void main() {
  late _Gateway gateway;
  late int edited;

  setUp(() {
    gateway = _Gateway();
    edited = 0;
  });

  Future<void> open(WidgetTester tester, {Object? balance = '1500000', bool frozen = false, String? frozenMessage}) async {
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(AgencyWalletHome(
      gateway: gateway,
      uploader: _Uploader(),
      name: 'QA agency',
      image: '',
      agencyId: 42,
      balance: balance,
      frozen: frozen,
      frozenMessage: frozenMessage,
      onEditData: () => edited++,
    )));
    await tester.pumpAndSettle();
  }

  testWidgets('the identity, the balance with the top-up button inside the card, the two actions, and the pencil that opens the data', (tester) async {
    await open(tester);

    expect(find.text('QA agency'), findsOneWidget);
    expect(find.byType(PublicIdView), findsOneWidget, reason: 'the ID of the agency, in the platform ID look');
    expect(find.descendant(of: find.byKey(const ValueKey('wallet_balance')), matching: find.byKey(const ValueKey('wallet_topup'))), findsOneWidget, reason: 'the top-up button is inside the balance card');
    expect(find.byKey(const ValueKey('wallet_transfer')), findsOneWidget);
    expect(find.byKey(const ValueKey('wallet_withdraw')), findsOneWidget);
    expect(find.text(AppNum.adaptive('1500000')), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('wallet_edit')));
    expect(edited, 1);
  });

  testWidgets('the balance hides behind dots and shows again', (tester) async {
    await open(tester);
    expect(find.text(AppBalanceCard.hiddenText), findsNothing);

    await tester.tap(find.byIcon(Icons.visibility_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text(AppBalanceCard.hiddenText), findsOneWidget);
  });

  testWidgets('the figures are the server\'s for the week, and another period asks again; 9e15 is written short (9Q) on one line', (tester) async {
    await open(tester);

    expect(gateway.asked, [StatsPeriod.week]);
    expect(find.text(AppNum.adaptive('9000000000000000')), findsOneWidget);

    await tester.tap(find.text(AgencyWalletStrings.periodMonth));
    await tester.pumpAndSettle();
    expect(gateway.asked.last, StatsPeriod.month);

    await tester.tap(find.text(AgencyWalletStrings.periodDay));
    await tester.pumpAndSettle();
    expect(gateway.asked.last, StatsPeriod.day);
  });

  testWidgets('the transferred figure carries the small chart of the period, one bar per slice the server sent', (tester) async {
    await open(tester);

    expect(find.byKey(const ValueKey('wallet_chart')), findsOneWidget);
    expect(tester.widget<AppBarChart>(find.byKey(const ValueKey('wallet_chart'))).values, [0, 5, 0, 40, 10, 0, 100]);
  });

  testWidgets('a pending top-up shows its strip on the card', (tester) async {
    gateway.pendingTopups = 2;
    await open(tester);

    expect(find.byKey(const ValueKey('wallet_pending_strip')), findsOneWidget);
  });

  testWidgets('a zero balance shows the zero strip, and failed figures have a retry', (tester) async {
    gateway.fail = true;
    await open(tester, balance: 0);

    expect(find.byKey(const ValueKey('wallet_zero_strip')), findsOneWidget);
    expect(find.byType(AppErrorView), findsOneWidget);
  });

  testWidgets('transfer with a zero balance opens the sheet that sends the agent to the top-up, not a grey button', (tester) async {
    await open(tester, balance: 0);

    await tester.tap(find.byKey(const ValueKey('wallet_transfer')));
    await tester.pumpAndSettle();

    expect(find.text(AgencyWalletStrings.zeroBalanceTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('zero_topup')), findsOneWidget);
  });

  testWidgets('a frozen agency has its banner and cannot top up, transfer or withdraw', (tester) async {
    await open(tester, frozen: true, frozenMessage: 'Frozen by the administration');

    expect(find.byKey(const ValueKey('wallet_frozen')), findsOneWidget);
    expect(find.text('Frozen by the administration'), findsOneWidget);
    expect(tester.widget<AppActionTile>(find.byKey(const ValueKey('wallet_transfer'))).onTap, isNull);
    expect(tester.widget<AppActionTile>(find.byKey(const ValueKey('wallet_withdraw'))).onTap, isNull);
    expect(tester.widget<AppBalanceAction>(find.byKey(const ValueKey('wallet_topup'))).onTap, isNull);
  });
}
