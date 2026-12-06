import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/features/agency/domain/entity/agency_more_info_entity.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/agency_member_screen/components/daily_data.dart';

/// Owner 11-16 (Taha's review 11-17): a figure up to 9e15 is read whole, never as the raw text or a number cut by a double. Owner 11-19: the
/// row shows it through AppNum.adaptive - a small one in full with grouping (99,999), a big one short (1.3M, 9Q).
Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('agency_big_numbers').path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() => Hive.close());

  const star = UserStarEntity(id: 1, uid: '100', name: 'Host', image: '', exp: '9000000000000000');
  const smallStar = UserStarEntity(id: 2, uid: '101', name: 'Host', image: '', exp: '99999');

  Future<void> show(WidgetTester t, Widget row) async {
    t.view.physicalSize = const Size(411 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(_host(row));
    await t.pump();
    t.takeException();
  }

  testWidgets("a hero's row shows the name but never the hero's diamonds (rank without other people's numbers)", (t) async {
    await show(t, const HerosRowMember(userStarEntity: star));
    expect(find.text('Host'), findsOneWidget);
    expect(find.text('9Q'), findsNothing);
    expect(find.text('9000000000000000'), findsNothing);
    await show(t, const HerosRowMember(userStarEntity: smallStar));
    expect(find.text('99,999'), findsNothing);
    expect(find.text('99999'), findsNothing);
  });

  testWidgets("a star's row shows the name and the id but never the star's diamonds (rank without other people's numbers)", (t) async {
    await show(t, const StarsRowMember(userStarEntity: star));
    expect(find.text('Host'), findsOneWidget);
    expect(find.text('9Q'), findsNothing);
    expect(find.text('9000000000000000'), findsNothing);
    await show(t, const StarsRowMember(userStarEntity: smallStar));
    expect(find.text('99,999'), findsNothing);
    expect(find.text('99999'), findsNothing);
  });

  testWidgets("the history row shows the agency's diamonds and coins used through AppNum.adaptive", (t) async {
    await show(t, const UserRowDatas(
      dataHistory: AgencyHistoryEntity(id: 1, uid: '100', image: '', name: 'Host', totalUsed: 99999, diamonds: 1250000),
      month: '10',
      year: '2026',
    ));
    expect(find.text('1.3M'), findsOneWidget);
    expect(find.text('99,999'), findsOneWidget);
  });

  test("the daily report shows a day's diamonds through AppNum.adaptive", () {
    final source = ReportDataSource(const [
      DalyReportsEntity(day: '2026-10-01', liveMinutes: 60, liveMinutesFormatted: '01:00', diamonds: '9000000000000000', isActiveDay: true),
      DalyReportsEntity(day: '2026-10-02', liveMinutes: 60, liveMinutesFormatted: '01:00', diamonds: '99999', isActiveDay: true),
      DalyReportsEntity(day: '2026-10-03', liveMinutes: 60, liveMinutesFormatted: '01:00', diamonds: '1.2K', isActiveDay: true),
    ]);
    String diamonds(int row) => source.rows[row].getCells().firstWhere((c) => c.columnName == 'diamonds').value as String;
    expect(diamonds(0), '9Q');
    expect(diamonds(1), '99,999');
    expect(diamonds(2), '1.2K', reason: 'the server ships the day already shortened (numToString): shown as it came, never 0');
  });

  testWidgets('the next level shows its diamonds and the diamonds left through AppNum.adaptive', (t) async {
    final state = AgencyHostReportState(
      requestState: RequestState.loaded,
      data: AgencyHostReportModel.fromJson({
        'user_salary': {'cut_amount': 0, 'salary': 0},
        'request_leave_agency': null,
        'host_can_leave_agency': true,
        'diamonds': '0',
        'live_minutes': '00:00:00',
        'active_days': '0',
        'current_target': null,
        'is_current_achieved': false,
        'next_target': {'level': 1, 'diamonds': '9000000000000000', 'dollar_value': 10, 'remaining_diamonds': '99999'},
        'achieved_diamonds': 0,
      }),
    );
    await show(t, HostCenterTargetCard(state: state));
    expect(find.text('9Q'), findsOneWidget, reason: 'the next level');
    expect(find.textContaining(': 99,999'), findsOneWidget, reason: 'the diamonds left');
  });
}
