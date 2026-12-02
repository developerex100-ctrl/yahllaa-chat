import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/balance/balance_store.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_models.dart';

/// Clients price $1 at 10-50 million coins: balances reach 100 billion and past. The wallet's readers keep every unit up to 9e15 and
/// accept the shapes the server sends a big figure in (a decimal string, E-notation, a double).
void main() {
  const hundredBillion = 100000000000;
  const nineQuadrillion = 9000000000000000;

  group('BalanceAmount.whole', () {
    test('reads 100 billion in every shape the server sends it', () {
      for (final raw in <Object>[hundredBillion, 100000000000.0, '100000000000', '100000000000.00', '1.0E+11', '1e11', ' 100,000,000,000 ']) {
        expect(BalanceAmount.whole(raw), hundredBillion, reason: '$raw');
      }
    });

    test('keeps the last unit of 9e15, which a double would round', () {
      expect(BalanceAmount.whole('9000000000000000'), nineQuadrillion);
      expect(BalanceAmount.whole('8999999999999999'), 8999999999999999);
      expect(BalanceAmount.whole('9007199254740993'), 9007199254740993, reason: '2^53 + 1 is not a double');
    });

    test('a negative is zero, and what is not a number is no value', () {
      expect(BalanceAmount.whole('-5'), 0);
      expect(BalanceAmount.whole('abc'), isNull);
      expect(BalanceAmount.whole(double.nan), isNull);
      expect(BalanceAmount.whole(null), isNull);
    });
  });

  group('the user diamond models', () {
    test('a summary and a conversion read 100 billion from a string, a double and E-notation', () {
      final summary = UserDiamondSummary.fromJson({'balance': '100000000000.00', 'diamonds_per_coin': '1.0E+4'});
      expect(summary.balance, hundredBillion);
      expect(summary.rate, 10000);

      final done = UserDiamondConversion.fromJson({
        'coins': 9000000000000000,
        'diamonds_taken': 100000000000.0,
        'diamond_balance': '8999999999999999',
        'coin_balance': '1.0E+11',
      });
      expect(done.coins, nineQuadrillion);
      expect(done.taken, hundredBillion);
      expect(done.diamondBalance, 8999999999999999);
      expect(done.coinBalance, hundredBillion);
    });
  });
}
