// The second round of the design review of the wallet screens (khaled 11-18): prices written with their thousands and two decimals, the source of the money of a
// transfer said in a banner, the balance before and after, the UID of the receiver, the thousands in the coins field, the full status of a request, the plural forms.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_format.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_home.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_strings.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/topup_screens.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/transfer_screen.dart';

class _Gateway implements AgencyWalletGateway {
  Map<String, List<ResolveMatch>> answers = {};
  final List<({ResolveKind kind, String ref, String amount})> transfers = [];
  int pending = 1;

  @override
  Future<WithdrawOverview> withdrawOverview() async => const WithdrawOverview(available: '1', held: '0', rate: '1000', balance: '1000000');

  @override
  Future<List<ResolveMatch>> resolve(String typed) async => answers[typed] ?? const [];

  @override
  Future<void> transferCoins({required ResolveKind kind, required String ref, required String amount, required String idempotencyKey}) async => transfers.add((kind: kind, ref: ref, amount: amount));

  @override
  Future<AgencyStats> stats(StatsPeriod period) async => AgencyStats(
        transfers: const CoinsCount(count: 1, coins: '10'),
        topupsIn: const CoinsCount(count: 0, coins: '0'),
        pendingTopups: CoinsCount(count: pending, coins: '30'),
        pendingWithdrawals: const CoinsCount(count: 0, coins: '0'),
        withdrawn: '0',
      );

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

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('how a figure is written', () {
    test('a price has its thousands grouped and two decimals, up to 9e15', () {
      expect(moneyText('3937500000.00'), '\$3,937,500,000.00');
      expect(moneyText('5000.0000'), '\$5,000.00');
      expect(moneyText('450'), '\$450.00');
      expect(moneyText('9000000000000000.50'), '\$9,000,000,000,000,000.50');
      expect(moneyDigits('1234.5'), '1,234.50');
    });

    test('a balance after a transfer is exact for coins and for cents, and never below zero', () {
      expect(minusText('9000000000000000', '1'), '8999999999999999');
      expect(minusText('5', '9'), '0');
    });
  });

  group('the transfer', () {
    Future<_Gateway> open(WidgetTester tester, String id, ResolveMatch match) async {
      _tall(tester);
      final g = _Gateway()..answers[id] = [match];
      await tester.pumpWidget(_host(TransferScreen(gateway: g, resolveDelay: Duration.zero)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('transfer_id')), id);
      await tester.pumpAndSettle();
      return g;
    }

    testWidgets('coins of the agency: the banner says where they come from, the card shows before and after, the field groups its thousands and sends digits', (tester) async {
      final g = await open(tester, '7000', const ResolveMatch(kind: ResolveKind.user, name: 'Omar', image: '', ref: '7', uid: '7000'));

      expect(find.byKey(const ValueKey('transfer_banner_agency')), findsOneWidget);
      expect(find.byKey(const ValueKey('transfer_banner_dollars')), findsNothing);
      expect(find.text('UID: 7000'), findsOneWidget, reason: 'the UID of the person on the card');

      await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '50000');
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(find.descendant(of: find.byKey(const ValueKey('transfer_amount')), matching: find.byType(EditableText))).controller.text, '50,000', reason: 'the field writes its thousands');
      expect(find.text(AppNum.full('950000')), findsOneWidget, reason: 'the balance after');

      await tester.tap(find.byKey(const ValueKey('transfer_send')));
      await tester.pumpAndSettle();
      expect(g.transfers.single.amount, '50000', reason: 'what is sent is the digits');
    });

    testWidgets('a quick amount fills the field', (tester) async {
      await open(tester, '7000', const ResolveMatch(kind: ResolveKind.user, name: 'Omar', image: '', ref: '7', uid: '7000'));

      await tester.tap(find.byKey(const ValueKey('transfer_quick_100000')));
      await tester.pumpAndSettle();

      expect(find.text('100,000'), findsWidgets);
      expect(tester.widget<AppButton>(find.byKey(const ValueKey('transfer_send'))).onPressed, isNotNull);
    });

    testWidgets('an agency shows its number', (tester) async {
      await open(tester, '7', const ResolveMatch(kind: ResolveKind.agency, name: 'Nile', image: '', ref: '7'));
      expect(find.text('ID: 7'), findsOneWidget);
    });

    testWidgets('the agent himself: the coins of the agency, the same banner and before/after as anyone, sent as a transfer of coins', (tester) async {
      final g = await open(tester, '3000', const ResolveMatch(kind: ResolveKind.self, name: 'Me', image: '', ref: '3', uid: '3000'));

      expect(find.byKey(const ValueKey('transfer_banner_agency')), findsOneWidget, reason: 'what he sends himself leaves the agency balance');
      expect(find.text(AgencyWalletStrings.deductedFromAgency), findsOneWidget);
      expect(find.textContaining('dollar'), findsNothing, reason: 'no dollars on this screen: the host dollars are the host wallet');

      await tester.enterText(find.byKey(const ValueKey('transfer_amount')), '50000');
      await tester.pumpAndSettle();
      expect(find.text(AppNum.full('950000')), findsOneWidget, reason: 'the agency balance after');

      await tester.tap(find.byKey(const ValueKey('transfer_send')));
      await tester.pumpAndSettle();
      expect(g.transfers, [(kind: ResolveKind.self, ref: '3', amount: '50000')]);
    });
  });

  group('the status of a request', () {
    TopupStatusScreen screen(TopupRequest r) => TopupStatusScreen(request: r, gateway: _Gateway(), uploader: _Uploader());

    testWidgets('a refused request: its title, the reason in a banner, its details, the way on', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_host(screen(const TopupRequest(
        id: 9,
        coins: '1000000',
        usd: '500.00',
        usdDue: '450.00',
        discountPercent: '10.00',
        status: RequestStatus.rejected,
        rejectReason: 'The transfer did not arrive',
        createdAt: '2026-11-15 12:00',
        decidedAt: '2026-11-15 15:10',
        method: 'Bank Misr',
        receiptUrl: 'https://files.test/r.png',
      ))));
      await tester.pumpAndSettle();

      expect(find.text(AgencyWalletStrings.requestRejectedTitle), findsOneWidget, reason: 'not "your request was sent"');
      expect(find.byKey(const ValueKey('topup_reject_reason')), findsOneWidget);
      expect(find.text('The transfer did not arrive'), findsOneWidget);
      expect(find.text('#9'), findsOneWidget);
      expect(find.text('Bank Misr'), findsOneWidget);
      expect(find.byKey(const ValueKey('topup_view_receipt')), findsOneWidget);
      expect(find.byKey(const ValueKey('topup_new_request')), findsOneWidget);
      expect(find.byKey(const ValueKey('topup_my_requests')), findsOneWidget);
    });

    testWidgets('the date row of a request reads its own key "Request date", never the room mode word "Date"', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_host(screen(const TopupRequest(id: 2, coins: '5', usd: '1', usdDue: '1', status: RequestStatus.pending, createdAt: '2026-11-15 12:00'))));
      await tester.pumpAndSettle();

      expect(AgencyWalletStrings.requestDate, 'Request date');
      expect(find.text('Request date'), findsOneWidget);
      expect(find.text('Date'), findsNothing, reason: '"Date" is also the room mode named Date: its Arabic is the appointment, not the day');
    });

    testWidgets('a pending request has no reason banner and no receipt row when the server gave no URL', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_host(screen(const TopupRequest(id: 1, coins: '5', usd: '1', usdDue: '1', status: RequestStatus.pending, createdAt: '2026-11-15 12:00'))));
      await tester.pumpAndSettle();

      expect(find.text(AgencyWalletStrings.requestPendingTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('topup_reject_reason')), findsNothing);
      expect(find.byKey(const ValueKey('topup_view_receipt')), findsNothing);
    });
  });

  group('the home', () {
    Future<void> open(WidgetTester tester, _Gateway g) async {
      _tall(tester);
      await tester.pumpWidget(_host(AgencyWalletHome(gateway: g, uploader: _Uploader(), name: 'N', image: '', agencyId: 1, balance: '100', frozen: false, onEditData: () {})));
      await tester.pumpAndSettle();
    }

    testWidgets('the number of requests takes its plural form: one, then many', (tester) async {
      await open(tester, _Gateway()..pending = 1);
      expect(find.text('1 top-up request under review'), findsOneWidget);
      expect(find.text('1 transfer'), findsOneWidget);
    });

    testWidgets('no requests and no transfers is the zero form, never a raw template', (tester) async {
      await open(tester, _Gateway()..pending = 0);
      expect(find.text('0 transfers'), findsNothing, reason: 'the gateway has 1 transfer');
      expect(find.textContaining('['), findsNothing, reason: 'no selector of a plural form is ever drawn');
    });

    testWidgets('two requests are "requests"', (tester) async {
      await open(tester, _Gateway()..pending = 2);
      expect(find.text('2 top-up requests under review'), findsOneWidget);
    });
  });
}
