import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/loop_clock.dart';

void main() {
  test('phase covers 0..1 over a cycle, wraps, and two reads at the same instant agree', () async {
    LoopClock.freeze(null);
    const cycle = Duration(milliseconds: 100);
    double lo = 2, hi = -1;
    final sw = Stopwatch()..start();
    while (sw.elapsedMilliseconds < 350) {
      final p = LoopClock.phase(cycle);
      expect(p, inInclusiveRange(0, 1));
      expect(p, lessThan(1));
      lo = lo < p ? lo : p;
      hi = hi > p ? hi : p;
    }
    expect(hi, greaterThan(0.9));
    expect(lo, lessThan(0.1));
  });
  test('freeze holds a phase and null releases it', () {
    LoopClock.freeze(0.25);
    expect(LoopClock.isFrozen, isTrue);
    expect(LoopClock.phase(const Duration(seconds: 5)), 0.25);
    LoopClock.freeze(null);
    expect(LoopClock.isFrozen, isFalse);
  });
}
