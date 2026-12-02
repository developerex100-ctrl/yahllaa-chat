import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';

/// Whoever fills the `gift.sent` place: records what the gifts announce.
class _Sent {
  final announcements = <PlaceContext>[];

  void fill() => Places.register(
        giftSentPlace,
        PlaceEntry(
          id: 'recorder',
          data: {'handle': (PlaceContext c) => announcements.add(c)},
        ),
      );

  List<(List<String>, int)> get credits => [
        for (final c in announcements)
          (c.get<List<String>>('receiverIds')!, c.get<int>('value')!),
      ];

  List<String> get coins => [
        for (final c in announcements)
          if (c.get<String>('myCoins') != null) c.get<String>('myCoins')!,
      ];
}

void main() {
  late GiftFrames wire;
  late _Sent effects;

  void send(String type, Map<String, dynamic> data) => wire.handlers[type]!(data);

  setUp(() {
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    MyDataModel.fromJson({'id': 42});
    wire = GiftFrames();
    Places.clear();
    effects = _Sent()..fill();
  });

  tearDown(() {
    Places.clear();
    MyDataModel.getInstance().clearInstance();
    GiftController().normalGiftsToShow.clear();
  });

  test('the gift owns exactly its wire types', () {
    expect(wire.handlers.keys.toSet(), {
      'showGifts',
      'showBanner',
    });
  });

  test('a gift frame is announced in the gift.sent place once, even when delivered twice', () {
    final data = {
      'frame_id': 'pk-1',
      'send_id': '7',
      'receiver_id': [3, 4],
      'userGiftTP': 50,
    };
    send('showGifts', data);
    send('showGifts', data);

    expect(effects.announcements, hasLength(1));
    expect(effects.credits.single.$1, ['3', '4']);
    expect(effects.credits.single.$2, 50);
  });

  test('the gifts announce the frame as it is; scoring it is the filler job', () {
    send('showGifts', {
      'frame_id': 'pk-3',
      'receiver_id': [3],
      'userGiftTP': 0,
    });
    send('showGifts', {'frame_id': 'pk-4', 'userGiftTP': 9});

    expect(effects.credits.map((c) => c.$1), [['3'], <String>[]]);
    expect(effects.credits.map((c) => c.$2), [0, 9]);
  });

  test('the sender balance on the frame is applied; another sender is not', () {
    send('showGifts', {'frame_id': 'c-1', 'send_id': '42', 'coins': '8500'});
    send('showGifts', {'frame_id': 'c-2', 'send_id': '99', 'coins': '1'});
    send('showGifts', {'frame_id': 'c-3', 'send_id': '42', 'coins': ''});

    expect(effects.coins, ['8500']);
    expect(effects.announcements[1].get<String>('myCoins'), isNull);
  });
}
