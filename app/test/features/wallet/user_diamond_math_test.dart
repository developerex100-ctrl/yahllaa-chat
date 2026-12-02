import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_math.dart';

/// The arithmetic of the user diamond exchange: whole coins, the rest of the diamonds stays (the server does the same sums).
void main() {
  test('coins are floor(amount / rate) and only the cost of the coins is taken', () {
    expect(UserDiamondMath.coinsFor(23, 5), 4);
    expect(UserDiamondMath.costFor(23, 5), 20);
    expect(UserDiamondMath.coinsFor(4, 5), 0);
    expect(UserDiamondMath.costFor(4, 5), 0);
    expect(UserDiamondMath.coinsFor(10, 1), 10);
  });

  test('a rate below one or an empty amount gives nothing', () {
    expect(UserDiamondMath.coinsFor(100, 0), 0);
    expect(UserDiamondMath.coinsFor(0, 5), 0);
    expect(UserDiamondMath.maxConvertible(100, 0), 0);
  });

  test('"All" is the largest whole number of coins the balance holds', () {
    expect(UserDiamondMath.maxConvertible(3405, 10), 3400);
    expect(UserDiamondMath.maxConvertible(9, 10), 0);
    expect(UserDiamondMath.maxConvertible(10, 10), 10);
  });

  test('the issue of an amount: empty, over the balance, below one coin, or none', () {
    expect(UserDiamondMath.issue(amount: null, balance: 50, rate: 5), UserDiamondIssue.empty);
    expect(UserDiamondMath.issue(amount: 0, balance: 50, rate: 5), UserDiamondIssue.empty);
    expect(UserDiamondMath.issue(amount: 51, balance: 50, rate: 5), UserDiamondIssue.overBalance);
    expect(UserDiamondMath.issue(amount: 4, balance: 50, rate: 5), UserDiamondIssue.belowMinimum);
    expect(UserDiamondMath.issue(amount: 23, balance: 50, rate: 5), isNull);
    expect(UserDiamondMath.issue(amount: 50, balance: 50, rate: 5), isNull);
  });
}
