import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/features/agency/agency_figure.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/agency_member_screen/components/daily_data.dart';

/// Agencies 1.8.14: the host report ships its diamonds as whole numbers (`diamonds_raw`, `window_diamonds_raw`,
/// `daly_reports[].diamonds_raw`) next to the text the server shortened. The app reads the whole number and writes it
/// through AppNum (cut, never rounded up); an older server without it is shown its text as it came.
Map<String, dynamic> _report({bool raw = true}) => {
      'diamonds': '400.1K',
      'window_diamonds': '6M',
      if (raw) 'diamonds_raw': 400111,
      if (raw) 'window_diamonds_raw': 5964575,
      'daly_reports': [
        {'day': '07-09', 'live_minutes': 0, 'live_minutes_formatted': '00:00:00', 'diamonds': '400K', 'is_active_day': false, if (raw) 'diamonds_raw': 400000},
        {'day': '09-09', 'live_minutes': 0, 'live_minutes_formatted': '00:00:00', 'diamonds': '1.2K', 'is_active_day': false, if (raw) 'diamonds_raw': 1250},
      ],
    };

void main() {
  test('a new server: the whole numbers, written through AppNum and cut', () {
    final r = AgencyHostReportModel.fromJson(_report());
    expect(agencyFigure(r.diamonds), '400.1K');
    expect(r.diamonds, '400111');
    expect(agencyFigure(r.windowDiamonds), '5.9M', reason: 'cut: the server text says 6M, the host has not reached it');
    expect(r.dalyReports!.map((d) => agencyFigure(d.diamonds)).toList(), ['400K', '1,250']);
  });

  test('an older server without them: the server text, as it came', () {
    final r = AgencyHostReportModel.fromJson(_report(raw: false));
    expect(agencyFigure(r.diamonds), '400.1K');
    expect(agencyFigure(r.windowDiamonds), '6M');
    expect(r.dalyReports!.map((d) => agencyFigure(d.diamonds)).toList(), ['400K', '1.2K']);
  });

  test('no window on either: null stays null (the card hides the window)', () {
    final r = AgencyHostReportModel.fromJson({'diamonds': '0'});
    expect(r.windowDiamonds, isNull);
  });

  test("the daily table reads the day's whole number", () {
    final r = AgencyHostReportModel.fromJson(_report());
    final source = ReportDataSource(r.dalyReports!);
    String cell(int row) => source.rows[row].getCells().firstWhere((c) => c.columnName == 'diamonds').value as String;
    expect(cell(1), '1,250', reason: 'the server text 1.2K is the fallback only');
  });
}
