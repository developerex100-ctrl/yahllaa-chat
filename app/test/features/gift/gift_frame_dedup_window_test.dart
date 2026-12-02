import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_frame_dedup.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';

/// The same server gift frame delivered again is counted once inside the window ([GiftFrames.frameDedupWindow], 5 minutes) and counts again after it.
void main() {
  late DateTime now;
  late GiftFrames wire;
  var announced = 0;

  void send(Map<String, dynamic> data) => wire.handlers['showGifts']!(data);

  Map<String, dynamic> frame(String id) => {'frame_id': id, 'send_id': '7', 'receiver_id': [3], 'userGiftTP': 50};

  setUp(() {
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    MyDataModel.fromJson({'id': 42});
    now = DateTime(2026, 11, 20, 12);
    wire = GiftFrames(clock: () => now);
    announced = 0;
    Places.clear();
    Places.register(giftSentPlace, PlaceEntry(id: 'recorder', data: {'handle': (PlaceContext c) => announced++}));
  });

  tearDown(() {
    Places.clear();
    MyDataModel.getInstance().clearInstance();
    GiftController().normalGiftsToShow.clear();
  });

  test('the window is five minutes', () {
    expect(GiftFrames.frameDedupWindow, const Duration(minutes: 5));
  });

  test('a frame delivered again 4 minutes 59 seconds later is dropped', () {
    send(frame('f-1'));
    now = now.add(const Duration(minutes: 4, seconds: 59));
    send(frame('f-1'));
    expect(announced, 1);
  });

  test('a frame delivered again 30 seconds and a minute later is still dropped (the old window let these through)', () {
    send(frame('f-2'));
    now = now.add(const Duration(seconds: 31));
    send(frame('f-2'));
    now = now.add(const Duration(minutes: 1));
    send(frame('f-2'));
    expect(announced, 1);
  });

  test('a frame with the same id after the window counts again', () {
    send(frame('f-3'));
    now = now.add(const Duration(minutes: 5, seconds: 1));
    send(frame('f-3'));
    expect(announced, 2);
  });

  test('another frame id inside the window is not dropped', () {
    send(frame('f-4'));
    now = now.add(const Duration(seconds: 2));
    send(frame('f-5'));
    expect(announced, 2);
  });

  group('the remembered ids stay bounded', () {
    test('thousands of ids are cleaned after the window, and not on every frame', () {
      var t = DateTime(2026, 11, 20, 12);
      final dedup = GiftFrameDedup(window: GiftFrames.frameDedupWindow, clock: () => t);

      for (var i = 0; i < 3000; i++) {
        expect(dedup.isDuplicate('a-$i'), isFalse);
      }
      expect(dedup.remembered, 3000);

      // a minute on (less than a third of the window): one more frame does not sweep the map
      t = t.add(const Duration(minutes: 1));
      dedup.isDuplicate('b-0');
      expect(dedup.remembered, 3001, reason: 'no sweep of the whole map on each frame');

      // after the window the old ones are gone as soon as the next frames come
      t = t.add(const Duration(minutes: 4, seconds: 2));
      dedup.isDuplicate('c-0');
      expect(dedup.remembered, lessThan(5), reason: 'the 3000 expired ids are dropped');
      expect(dedup.isDuplicate('a-1'), isFalse, reason: 'an expired id counts again');
    });

    test('the map is swept once per third of the window: an expired id waits for the next sweep', () {
      var t = DateTime(2026, 11, 20, 12);
      final dedup = GiftFrameDedup(window: GiftFrames.frameDedupWindow, clock: () => t);
      dedup.isDuplicate('old');
      t = t.add(const Duration(minutes: 4));
      dedup.isDuplicate('n1'); // sweeps (4 minutes since the first frame); 'old' is still inside the window
      t = t.add(const Duration(minutes: 1, seconds: 30));
      dedup.isDuplicate('n2'); // 'old' has expired, but the last sweep was 1:30 ago, under a third of the window (1:40)
      expect(dedup.remembered, 3, reason: 'not swept on every frame');
      t = t.add(const Duration(seconds: 15));
      dedup.isDuplicate('n3'); // 1:45 since the last sweep
      expect(dedup.remembered, 3, reason: 'old is gone now: n1, n2, n3');
    });

    test('an id inside the window is still dropped after a sweep', () {
      var t = DateTime(2026, 11, 20, 12);
      final dedup = GiftFrameDedup(window: GiftFrames.frameDedupWindow, clock: () => t);
      dedup.isDuplicate('x');
      t = t.add(const Duration(minutes: 2));
      dedup.isDuplicate('y'); // sweeps: 'x' is still inside the window
      expect(dedup.isDuplicate('x'), isTrue);
    });
  });
}
