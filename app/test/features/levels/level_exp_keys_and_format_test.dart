// The multiplier is per source on the server now: exp_sender / exp_receiver are gone from api/user-levels.
// #152: whole-number experience renders without ".0"; charge_level.exp_charge
// is parsed so the Charge tab no longer shows the sender rate.
import 'package:general/src/features/levels/exp_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/data/level_model.dart';
import 'package:general/src/features/levels/data/charge_level_model.dart';

void main() {
  group('LevelModel.fromJson', () {
    test('the global multiplier keys are not read any more', () {
      final m = LevelModel.fromJson(const {'sender_level': 3, 'exp_sender': 2});
      expect(m.senderLevel, 3);
    });
  });

  group('ChargeLevelModel exp_charge', () {
    test('number and numeric string parse; missing stays null', () {
      expect(ChargeLevelModel.fromJson(const {'exp_charge': 2}).expCharge, 2);
      expect(ChargeLevelModel.fromJson(const {'exp_charge': '1.5'}).expCharge,
          1.5);
      expect(ChargeLevelModel.fromJson(const {}).expCharge, isNull);
    });
  });

  group('formatExp', () {
    test('whole doubles lose the .0', () {
      expect(formatExp(8050.0), '8050');
      expect(formatExp('8050.0'), '8050');
      expect(formatExp(7), '7');
    });
    test('fractions stay, junk is empty', () {
      expect(formatExp(0.25), '0.25');
      expect(formatExp(null), '');
      expect(formatExp('abc'), '');
      expect(formatExp(double.nan), '');
    });
  });
}
