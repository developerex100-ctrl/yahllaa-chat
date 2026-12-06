import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/charge_rates.dart';

/// The charge rates as payment and the agency wallet read them: the agency
/// feature provides the source; a build without it reads no rates.
void main() {
  setUp(ChargeRates.clear);

  test('a build where nobody provides the rates reads none', () async {
    expect(ChargeRates.available, isFalse);
    expect(ChargeRates.current, same(ChargeRates.none));
    expect(ChargeRates.current.latest.value, isNull);
    expect(await ChargeRates.current.refresh(), isNull);
    expect(ChargeRates.current.latest.value, isNull);
  });

  test('the provided source answers; providing again replaces it', () async {
    final first = _Source(const _Snapshot(1));
    final second = _Source(const _Snapshot(2));
    ChargeRates.provide(first);
    ChargeRates.provide(second);
    expect(ChargeRates.available, isTrue);
    final read = await ChargeRates.current.refresh();
    expect(read!.rateFor('user'), 2);
    expect(ChargeRates.current.latest.value, same(read));
    expect(first.refreshes, 0);
    expect(second.refreshes, 1);
  });

  test('clear goes back to no rates', () {
    ChargeRates.provide(_Source(const _Snapshot(1)));
    ChargeRates.clear();
    expect(ChargeRates.available, isFalse);
    expect(ChargeRates.current.latest.value, isNull);
  });
}

class _Snapshot implements ChargeRatesSnapshot {
  const _Snapshot(this.rate);
  final num rate;

  @override
  num? rateFor(String target) => rate;

  @override
  num? minimumFor(String target) => null;

  @override
  bool enabledFor(String target) => true;

  @override
  bool get withdrawWindowOpen => true;

  @override
  double? get balanceUsd => null;
}

class _Source implements ChargeRatesSource {
  _Source(this.next);
  final ChargeRatesSnapshot next;
  final ValueNotifier<ChargeRatesSnapshot?> _latest =
      ValueNotifier<ChargeRatesSnapshot?>(null);
  int refreshes = 0;

  @override
  ValueListenable<ChargeRatesSnapshot?> get latest => _latest;

  @override
  Future<ChargeRatesSnapshot?> refresh() async {
    refreshes++;
    return _latest.value = next;
  }
}
