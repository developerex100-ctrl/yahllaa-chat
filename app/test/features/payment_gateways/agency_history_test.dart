// The history of the charging agency: the movements in one list, filtered and paged by the server. The screen asks, writes what comes, and asks again with the
// cursor of the last page; a filter starts the list again from the first page.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/agency_wallet_strings.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/history_screen.dart';

ActivityItem _item(ActivityKind kind, int id, {RequestStatus status = RequestStatus.approved, String coins = '1000', String who = 'Ahmed', bool square = false}) =>
    ActivityItem(kind: kind, id: id, coins: coins, status: status, at: '2026-11-18 10:0$id', counterpartyName: who, counterpartyImage: '', square: square);

class _Gateway implements AgencyWalletGateway {
  final List<({String type, String status, String? cursor})> asked = [];
  bool fail = false;
  late ActivityPage Function(String type, String status, String? cursor) answer;

  @override
  Future<ActivityPage> activity({String type = 'all', String status = 'all', String? cursor}) async {
    asked.add((type: type, status: status, cursor: cursor));
    if (fail) throw Exception('down');
    return answer(type, status, cursor);
  }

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

  setUp(() => gateway = _Gateway());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(AgencyHistoryScreen(gateway: gateway)));
    await tester.pumpAndSettle();
  }

  testWidgets('each movement is a row: a top-up is a gain once approved, a withdrawal and a transfer go out, a refused one is struck', (tester) async {
    gateway.answer = (t, s, c) => ActivityPage(items: [
          _item(ActivityKind.topup, 1, square: true, who: 'Bank One'),
          _item(ActivityKind.transfer, 2),
          _item(ActivityKind.withdraw, 3, status: RequestStatus.pending, square: true, who: 'Bank Two'),
          _item(ActivityKind.topup, 4, status: RequestStatus.rejected, square: true, who: 'Bank One'),
        ], next: null);
    await open(tester);

    final topup = tester.widget<AppTransactionRow>(find.byKey(const ValueKey('movement_topup_1')));
    expect(topup.gain, isTrue);
    expect(topup.sign, '+');
    expect(tester.widget<AppTransactionRow>(find.byKey(const ValueKey('movement_transfer_2'))).sign, '-');
    expect(tester.widget<AppTransactionRow>(find.byKey(const ValueKey('movement_transfer_2'))).person, isTrue, reason: 'a person is a circle');
    expect(tester.widget<AppTransactionRow>(find.byKey(const ValueKey('movement_withdraw_3'))).chip, isNotNull, reason: 'pending says so');
    final refused = tester.widget<AppTransactionRow>(find.byKey(const ValueKey('movement_topup_4')));
    expect(refused.struck, isTrue);
    expect(refused.gain, isFalse, reason: 'a refused top-up is not a gain');
  });

  testWidgets('the next page is asked with the cursor of the last one and added after it, until there is no cursor', (tester) async {
    gateway.answer = (t, s, c) => c == null
        ? ActivityPage(items: [_item(ActivityKind.transfer, 1)], next: 'cur-1')
        : ActivityPage(items: [_item(ActivityKind.transfer, 2)], next: null);
    await open(tester);

    expect(find.byKey(const ValueKey('movement_transfer_2')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('history_more')));
    await tester.pumpAndSettle();

    expect(gateway.asked.last.cursor, 'cur-1');
    expect(find.byKey(const ValueKey('movement_transfer_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('movement_transfer_2')), findsOneWidget);
    expect(find.byKey(const ValueKey('history_more')), findsNothing, reason: 'no cursor, no more');
  });

  testWidgets('a filter asks the server again from the first page with that kind and state', (tester) async {
    gateway.answer = (t, s, c) => ActivityPage(items: [_item(ActivityKind.withdraw, 7, status: RequestStatus.pending)], next: 'x');
    await open(tester);

    await tester.tap(find.descendant(of: find.byKey(const ValueKey('history_type')), matching: find.text(AgencyWalletStrings.filterWithdraw)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('history_status_pending')));
    await tester.tap(find.byKey(const ValueKey('history_status_pending')));
    await tester.pumpAndSettle();

    expect(gateway.asked.last, (type: 'withdraw', status: 'pending', cursor: null));
  });

  testWidgets('nothing is an empty state, a filter that matches nothing says so, and a failure has a retry', (tester) async {
    gateway.answer = (t, s, c) => const ActivityPage(items: [], next: null);
    await open(tester);
    expect(find.text(AgencyWalletStrings.noMovements), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('history_status_rejected')));
    await tester.tap(find.byKey(const ValueKey('history_status_rejected')));
    await tester.pumpAndSettle();
    expect(find.text(AgencyWalletStrings.noMatchingMovements), findsOneWidget);

    gateway.fail = true;
    await tester.ensureVisible(find.byKey(const ValueKey('history_status_all')));
    await tester.tap(find.byKey(const ValueKey('history_status_all')));
    await tester.pumpAndSettle();
    expect(find.byType(AppErrorView), findsOneWidget);
  });
}
