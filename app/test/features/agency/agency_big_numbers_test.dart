import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/data/model/agency_history_model.dart';
import 'package:general/src/features/agency/data/model/agency_more_info_model.dart';
import 'package:general/src/features/agency/data/model/agency_target_model.dart';

/// Owner 11-16: a coin or diamond figure reaches 100,000,000,000 and past (clients set $1 = 50,000,000 coins). The agency models read it whole, from
/// a number or from the decimal text the server sends, past 2^53 without losing a unit; a `.toInt()` on a String used to throw, and a double read
/// lost the last digits.
void main() {
  test('the history reads a hundred billion used, whether the server sends a number or decimal text', () {
    expect(AgencyHistoryModel.fromJson({'total_used': 100000000000, 'diamonds': 1}).totalUsed, 100000000000);
    expect(AgencyHistoryModel.fromJson({'total_used': '100000000000.00', 'diamonds': 1}).totalUsed, 100000000000);
    final past = AgencyHistoryModel.fromJson({'total_used': '9007199254740993', 'diamonds': '9007199254740993'});
    expect(past.totalUsed, 9007199254740993, reason: 'one more than 2^53: a double read gives ...992');
    expect(past.diamonds, 9007199254740993);
  });

  test("the agency's target figure is whole past 2^53 and a text figure no longer throws", () {
    final data = HostSAgencyDataModel.fromJson({'salary': '12.50', 'target': '9007199254740993', 'star': [], 'hero': []});
    expect(data.target, 9007199254740993, reason: 'one more than 2^53: a double would read ...992');
    expect(HostSAgencyDataModel.fromJson({'target': null}).target, 0);
  });

  test('the overall stats read text figures (the server sends decimals as text)', () {
    final stats = OverallStatsModel.fromJson({
      'target': '1500.75',
      'rate_percentage': '12.5',
      'user': {'days': '20', 'minutes': 600},
    });
    expect(stats.target, 1500.75);
    expect(stats.ratePercentage, 12.5);
    expect(stats.days, 20);
    expect(stats.minutes, 600);
  });

  test('the diamonds left to the next level are whole past 2^53 and shown grouped', () {
    final target = AgencyTargetModel.fromJson({'level': 3, 'diamonds': '100000000000', 'remaining_diamonds': '9007199254740993'});
    expect(target.remainingDiamonds, 9007199254740993);
    expect(AppNum.full(target.remainingDiamonds), '9,007,199,254,740,993');
    expect(AppNum.toInt64(target.diamonds), 100000000000);
  });
}
