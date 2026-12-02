import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_combo_session.dart';

class _Rec {
  final starts = <GiftComboBatch>[];
  final flushes = <GiftComboBatch>[];
  int n = 0;

  GiftComboSession make(Duration Function() delay) => GiftComboSession(
    delay: delay,
    onStart: starts.add,
    onFlush: flushes.add,
    makeNonce: () => 'n${++n}',
  );
}

void main() {
  test('a delay of ZERO is a real setting: every tap leaves at once on its own, with no timer', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => Duration.zero);

      s.tap(1);
      s.tap(1);
      s.tap(9);

      expect(r.flushes.map((b) => b.units), [1, 1, 9]);
      expect(r.flushes.map((b) => b.nonce).toSet().length, 3, reason: 'each its own key');
      expect(r.starts.length, 3);
      expect(async.nonPeriodicTimerCount, 0, reason: 'zero is never turned into a one second default');
      expect(s.isOpen, isFalse);
    });
  });

  test('a window of 4 seconds: the taps are counted, every tap restarts it, and the batch leaves once with the exact count', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => const Duration(seconds: 4));

      s.tap(1);
      expect(s.taps, 1);
      async.elapse(const Duration(seconds: 1));
      s.tap(1);
      async.elapse(const Duration(milliseconds: 1500));
      s.tap(1);
      expect(s.taps, 3);
      expect(s.units, 3);

      async.elapse(const Duration(milliseconds: 3999));
      expect(r.flushes, isEmpty, reason: 'the window restarted at the last tap');
      async.elapse(const Duration(milliseconds: 1));
      expect(r.flushes.length, 1);
      expect(r.flushes.single.units, 3);
      expect(r.flushes.single.taps, 3);
      expect(s.isOpen, isFalse);
      async.elapse(const Duration(seconds: 30));
      expect(r.flushes.length, 1, reason: 'sent once, never again');
    });
  });

  test('the count picked (1 / 9 / 99 / 999) is part of the same combo: each tap adds what was picked at that tap', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => const Duration(seconds: 2));

      s.tap(9);
      s.tap(99);
      s.tap(1);
      async.elapse(const Duration(seconds: 2));

      expect(r.flushes.single.units, 109);
      expect(r.flushes.single.taps, 3);
    });
  });

  test('a hundred taps are a hundred gifts in one send, one drawing', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => const Duration(seconds: 2));

      for (var i = 0; i < 100; i++) {
        s.tap(1);
        async.elapse(const Duration(milliseconds: 30));
      }
      async.elapse(const Duration(seconds: 2));

      expect(r.starts.length, 1, reason: 'drawn once');
      expect(r.flushes.length, 1);
      expect(r.flushes.single.units, 100);
      expect(r.flushes.single.nonce, r.starts.single.nonce, reason: 'the drawing and the send are the same key');
    });
  });

  test('nothing is lost and nothing is counted twice: a tap after the flush is a new batch with a new key', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => const Duration(seconds: 1));

      s.tap(1);
      s.tap(1);
      async.elapse(const Duration(seconds: 1));
      s.tap(1);
      async.elapse(const Duration(seconds: 1));

      expect(r.flushes.map((b) => b.units), [2, 1]);
      expect(r.flushes[0].nonce, isNot(r.flushes[1].nonce));
      expect(r.flushes.fold<int>(0, (a, b) => a + b.units), 3, reason: 'every tap counted exactly once');
    });
  });

  test('a tap made while the flush runs (the send takes time) starts a clean batch', () {
    fakeAsync((async) {
      late GiftComboSession s;
      final flushed = <GiftComboBatch>[];
      var n = 0;
      s = GiftComboSession(
        delay: () => const Duration(seconds: 1),
        onStart: (_) {},
        onFlush: (b) {
          flushed.add(b);
          if (flushed.length == 1) s.tap(5);
        },
        makeNonce: () => 'n${++n}',
      );

      s.tap(1);
      async.elapse(const Duration(seconds: 1));
      expect(flushed.single.units, 1);
      expect(s.units, 5, reason: 'the new tap is in the new batch, not lost with the old one');
      async.elapse(const Duration(seconds: 1));
      expect(flushed.map((b) => b.units), [1, 5]);
    });
  });

  test('closing the sheet sends what was tapped, once; a second close sends nothing', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => const Duration(seconds: 4));

      s.tap(1);
      s.tap(9);
      s.dispose();
      s.dispose();
      async.elapse(const Duration(seconds: 10));

      expect(r.flushes.length, 1);
      expect(r.flushes.single.units, 10);
    });
  });

  test('the window is read at every tap: the panel may change it between two taps', () {
    fakeAsync((async) {
      final r = _Rec();
      var delay = const Duration(seconds: 4);
      final s = r.make(() => delay);

      s.tap(1);
      delay = Duration.zero;
      s.tap(1);

      expect(r.flushes.single.units, 2, reason: 'the second tap met a zero window and sent the batch at once');
    });
  });

  test('a tap of nothing (below 1) is ignored', () {
    fakeAsync((async) {
      final r = _Rec();
      final s = r.make(() => Duration.zero);
      s.tap(0);
      s.tap(-3);
      expect(r.flushes, isEmpty);
      expect(r.starts, isEmpty);
    });
  });
}
