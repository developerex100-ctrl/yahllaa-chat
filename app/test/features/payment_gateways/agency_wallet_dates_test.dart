// The dates of the charging agency's wallet (11-29): the server writes a moment as `2026-11-29T09:43:50+00:00` and the history list and the status of a
// withdrawal drew it as it came. Both screens now say it in the words of the language (`whenText`); a moment that is not there (a request not decided yet)
// draws nothing instead of failing.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_api.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/history_screen.dart';
import 'package:general/src/features/payment_gateways/presentation/agency_wallet/withdraw_screens.dart';

const String _iso = '2026-11-29T09:43:50+00:00';
final RegExp _raw = RegExp(r'\d{2}:\d{2}:\d{2}\+00:00|\dT\d');

class _Gateway implements AgencyWalletGateway {
  @override
  Future<ActivityPage> activity({String type = 'all', String status = 'all', String? cursor}) async => const ActivityPage(
        items: [ActivityItem(kind: ActivityKind.transfer, id: 1, coins: '1000', status: RequestStatus.approved, at: _iso, counterpartyName: 'Ahmed', counterpartyImage: '', square: false)],
        next: null,
      );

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

/// every line of text on the screen, the rich ones as they read
List<String> _texts(WidgetTester tester) => [
      for (final w in tester.allWidgets.whereType<Text>()) w.textSpan?.toPlainText() ?? w.data ?? '',
      for (final w in tester.allWidgets.whereType<RichText>()) w.text.toPlainText(),
    ];

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the history row says the day and the time in words, not the raw moment of the server', (tester) async {
    _tall(tester);
    await tester.pumpWidget(_host(AgencyHistoryScreen(gateway: _Gateway())));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('movement_transfer_1')), findsOneWidget);
    expect(_texts(tester).where(_raw.hasMatch), isEmpty);
    expect(find.textContaining('29 Nov 2026'), findsWidgets, reason: 'the moment is written');
  });

  testWidgets('the status of a withdrawal says the moments in words; a moment not decided yet (null) draws no time', (tester) async {
    _tall(tester);
    const decided = WithdrawRequest(id: 1, method: 'Bank', coins: '1000', usd: '1', fee: '0', net: '1', status: RequestStatus.approved, createdAt: _iso, decidedAt: _iso);
    await tester.pumpWidget(_host(const WithdrawStatusScreen(request: decided)));
    await tester.pumpAndSettle();
    expect(_texts(tester).where(_raw.hasMatch), isEmpty);
    expect(find.textContaining('29 Nov 2026'), findsWidgets);

    const noDecision = WithdrawRequest(id: 2, method: 'Bank', coins: '1000', usd: '1', fee: '0', net: '1', status: RequestStatus.approved, createdAt: _iso);
    await tester.pumpWidget(_host(const WithdrawStatusScreen(request: noDecision)));
    await tester.pumpAndSettle();
    expect(_texts(tester).where(_raw.hasMatch), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
