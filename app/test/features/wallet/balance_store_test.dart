import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/balance/balance_store.dart';

/// A fetcher the test answers by hand, one reply per call.
class _Server {
  final calls = <Completer<BalanceReading>>[];

  Future<BalanceReading> fetch() {
    final c = Completer<BalanceReading>();
    calls.add(c);
    return c.future;
  }

  void reply(int index, {int coins = 0, int diamonds = 0, double userUsd = 0}) =>
      calls[index].complete(
          BalanceReading(coins: coins, diamonds: diamonds, userUsd: userUsd));

  void fail(int index) => calls[index].completeError(Exception('network'));
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late _Server server;
  late BalanceStore store;

  setUp(() {
    server = _Server();
    store = BalanceStore(fetch: server.fetch);
  });

  Future<void> loaded(int coins) async {
    final f = store.refresh();
    server.reply(server.calls.length - 1, coins: coins);
    await f;
  }

  test('before the first load the balance is unknown, not zero, and adjusting changes nothing but asks for the real figure', () async {
    expect(store.snapshot.value.loaded, isFalse);
    store.adjustLocally(coins: -50);
    expect(server.calls.length, 1);
    expect(store.snapshot.value, BalanceSnapshot.unknown);
  });

  test('calls made while a fetch is in flight share one follow-up fetch, each waits for a fetch that started after it', () async {
    final first = store.refresh();
    final second = store.refresh();
    final third = store.refresh();
    expect(server.calls.length, 1);
    server.reply(0, coins: 10);
    final a = await first;
    await _settle();
    expect(server.calls.length, 2, reason: 'one follow-up for both late callers');
    expect(a.coins, 10);
    var secondDone = false;
    unawaited(second.then((_) => secondDone = true));
    await _settle();
    expect(secondDone, isFalse, reason: 'it asked after fetch 1 started: it needs fetch 2');
    server.reply(1, coins: 20);
    expect((await second).coins, 20);
    expect((await third).coins, 20);
    expect(server.calls.length, 2);
  });

  test('a reply that started before an adjustment is dropped and the shown amount stays the adjusted one', () async {
    await loaded(500);
    final pending = store.refresh();
    expect(server.calls.length, 2);
    store.adjustLocally(coins: -100);
    expect(store.snapshot.value.coins, 400);
    server.reply(1, coins: 500);
    await _settle();
    expect(store.snapshot.value.coins, 400, reason: 'the stale 500 never shows');
    expect(server.calls.length, 3, reason: 'a fetch started after the adjustment');
    server.reply(2, coins: 400);
    expect((await pending).coins, 400);
    expect(store.snapshot.value.coins, 400);
  });

  test('a server-confirmed amount makes the reply of a fetch that started before it stale', () async {
    await loaded(500);
    final pending = store.refresh();
    store.acceptServerCoins('300');
    expect(store.snapshot.value.coins, 300);
    server.reply(1, coins: 500);
    await _settle();
    expect(store.snapshot.value.coins, 300, reason: 'the stale 500 never shows');
    expect(server.calls.length, 3, reason: 'a fetch started after the confirmed amount');
    server.reply(2, coins: 300);
    expect((await pending).coins, 300);
  });

  test('a confirmed amount with nobody waiting starts no fetch', () async {
    await loaded(500);
    store.acceptServerCoins('450');
    await _settle();
    expect(server.calls.length, 1);
  });

  test('a fetch that never answers times out instead of holding every caller', () async {
    final slow = BalanceStore(
      fetch: () => Completer<BalanceReading>().future,
      timeout: const Duration(milliseconds: 20),
    );
    final s = await slow.refresh();
    expect(s.error, isTrue);
    expect(s.loaded, isFalse);
  });

  test('every adjustment is followed by a refresh on its own', () async {
    await loaded(100);
    store.adjustLocally(coins: -10);
    expect(server.calls.length, 2);
    server.reply(1, coins: 90);
    await _settle();
    expect(store.snapshot.value.coins, 90);
  });

  test('adjustments are deltas and never go below zero', () async {
    await loaded(30);
    store.adjustLocally(coins: -100, diamonds: -5, userUsd: -1.5);
    final s = store.snapshot.value;
    expect([s.coins, s.diamonds, s.userUsd], [0, 0, 0]);
  });

  test('switching account: the old account\'s late reply never shows and the screen is unloaded', () async {
    await loaded(500);
    store.reset();
    expect(store.snapshot.value.loaded, isFalse);
    final b = store.refresh();
    final late = store.refresh();
    expect(server.calls.length, 2);
    server.reply(1, coins: 7);
    await _settle();
    expect(store.snapshot.value.loaded, isTrue);
    expect(store.snapshot.value.coins, 7);
    server.reply(2, coins: 7);
    await b;
    await late;
  });

  test('a reply of the previous account that lands after the switch is dropped', () async {
    final a = store.refresh();
    store.reset();
    server.reply(0, coins: 500);
    await a;
    await _settle();
    expect(store.snapshot.value.loaded, isFalse);
    expect(store.snapshot.value.coins, 0);
  });

  test('a server-confirmed amount updates the snapshot; text, decimals and junk are read safely', () async {
    await loaded(10);
    store.acceptServerCoins('42.00');
    expect(store.snapshot.value.coins, 42);
    store.acceptServerCoins('not a number');
    expect(store.snapshot.value.coins, 42);
    store.acceptServerCoins('-5');
    expect(store.snapshot.value.coins, 0);
    store.acceptServerCoins(null);
    expect(store.snapshot.value.coins, 0);
  });

  test('a network failure keeps the last amounts, flags the error and never flips loaded', () async {
    await loaded(500);
    final f = store.refresh();
    server.fail(1);
    final s = await f;
    expect(s.coins, 500);
    expect(s.error, isTrue);
    expect(s.loaded, isTrue);
    final g = store.refresh();
    server.reply(2, coins: 480);
    expect((await g).error, isFalse);
  });

  test('a failure before the first load leaves it unknown', () async {
    final f = store.refresh();
    server.fail(0);
    final s = await f;
    expect(s.loaded, isFalse);
    expect(s.error, isTrue);
  });

  test('BalanceAmount reads text safely', () {
    expect(BalanceAmount.whole('42.00'), 42);
    expect(BalanceAmount.whole(' 7 '), 7);
    expect(BalanceAmount.whole('x'), isNull);
    expect(BalanceAmount.whole(-3), 0);
    expect(BalanceAmount.money('1.5'), 1.5);
    expect(BalanceAmount.money('-1'), 0);
    expect(BalanceAmount.money(''), isNull);
  });
}
