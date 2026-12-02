import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';

/// The frame dedup keys on the frame's own id (`frame_id`), never on its look or on a short window: a re-publish of the same frame (the sweeper
/// republishes after a worker died, even 30 seconds later) is not drawn twice, and a second REAL gift that looks the same (a combo: same sender,
/// same receivers, same gift, same count) has its own id and is drawn; the sender's own gift, already drawn at the tap, is not drawn again.
void main() {
  late DateTime now;
  late GiftFrames wire;
  var credited = 0;

  Map<String, dynamic> gift(String id, {String? nonce}) => {
        'frame_id': id,
        'send_id': '7',
        'receiver_id': [3],
        'userGiftTP': 50,
        'showGift': 'rose.svga',
        'gift_price': 50,
        if (nonce != null) 'client_nonce': nonce,
      };

  void send(Map<String, dynamic> data) => wire.handlers['showGifts']!(data);

  int queued() => GiftController().normalGiftsToShow.length;

  setUp(() {
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    MyDataModel.fromJson({'id': 42});
    now = DateTime(2026, 11, 20, 12);
    wire = GiftFrames(clock: () => now);
    credited = 0;
    Places.clear();
    Places.register(giftSentPlace, PlaceEntry(id: 'recorder', data: {'handle': (PlaceContext c) => credited++}));
  });

  tearDown(() {
    Places.clear();
    MyDataModel.getInstance().clearInstance();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
  });

  test('a combo: the same gift, from the same sender, to the same receivers, in one second, with three ids, is credited and drawn three times', () {
    send(gift('combo-1'));
    now = now.add(const Duration(milliseconds: 300));
    send(gift('combo-2'));
    now = now.add(const Duration(milliseconds: 300));
    send(gift('combo-3'));

    expect(credited, 3, reason: 'each send is a gift of its own');
    expect(queued(), 3, reason: 'and each is drawn');
  });

  test('the same combo shape 20 seconds later, with new ids, is still three real gifts (nothing is dropped on the look)', () {
    send(gift('c-1'));
    now = now.add(const Duration(seconds: 20));
    send(gift('c-2'));
    now = now.add(const Duration(seconds: 20));
    send(gift('c-3'));

    expect(credited, 3);
    expect(queued(), 3);
  });

  test('the sweeper republishes the same frame 40 seconds later: it is not credited or drawn a second time', () {
    send(gift('sweep-1'));
    expect([credited, queued()], [1, 1]);

    now = now.add(const Duration(seconds: 40));
    send(gift('sweep-1'));

    expect([credited, queued()], [1, 1], reason: 'the second delivery of one frame id is dropped, past the old 30 seconds too');
  });

  test('the sender\'s own gift, drawn at the tap, is credited by its frame but not drawn again; the frame\'s republish later is neither', () {
    GiftSelfHeal.instance.markDrawnLocally('nonce-1');

    send(gift('mine-1', nonce: 'nonce-1'));
    expect(credited, 1, reason: 'the balance and the rest of the frame still count');
    expect(queued(), 0, reason: 'the sender already saw its gift at the tap');

    now = now.add(const Duration(seconds: 90));
    send(gift('mine-1', nonce: 'nonce-1'));
    expect([credited, queued()], [1, 0]);
  });

  test('another real gift of the same sender, with its own nonce, is drawn', () {
    GiftSelfHeal.instance.markDrawnLocally('nonce-1');
    send(gift('mine-1', nonce: 'nonce-1'));
    send(gift('mine-2', nonce: 'nonce-2'));

    expect(credited, 2);
    expect(queued(), 1, reason: 'the second send was not drawn at the tap, so its frame draws it');
  });

  test('a frame without an id (an old server) is never dropped: it has nothing to be recognised by', () {
    final noId = {'send_id': '7', 'receiver_id': [3], 'userGiftTP': 50, 'showGift': 'rose.svga', 'gift_price': 50};
    send(noId);
    send(noId);

    expect(credited, 2);
  });
}
