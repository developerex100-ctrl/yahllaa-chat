import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/presentation/rtm_handler/room_wire_routes_impl.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/gift/presentation/gift_session_place.dart';
import 'package:general/src/features/room/presentation/gifts/room_gift_places.dart';
import 'package:general/src/features/room/presentation/room_ports_impl.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/room/room.dart';

/// WHO IS ALLOWED TO DRAW A PAID GIFT.
///
/// The answer used to be "the phone that sent it, the moment the HTTP call came
/// back" — and, separately and in parallel, the backend, whose own frame every
/// client threw away. Two paths for one paid event, and the one the room
/// actually watched was the client's. Owner, 2026-09-04: «المرسِل يشوف هديته
/// فورًا — ده غلط، ده مرفوض. حتى المرسِل ما ينفعش يشوف هديته غير لما تتخصم.»
///
/// The answer now is: the backend, once, after the debit has committed — for
/// the sender exactly as for everybody else. These tests hold that from both
/// ends.
///
///   THE NEGATIVE (fails on the old code). A confirmed send draws NOTHING on
///   the sender's phone. The queue that feeds every gift animation is still
///   empty when `send()` has already returned success, and it fills only when
///   the server's frame arrives. On the old bloc the same send put the gift in
///   that queue synchronously, so `test_the_sender_draws_nothing...` fails
///   there with one item instead of none.
///
///   THE PROMISE. The sender does not pay for silence. If the server frame
///   never arrives — the publish is a queued HTTP call to the realtime engine
///   and it can be lost — the sender's watchdog draws the gift itself, once,
///   and a frame that turns up afterwards does not draw a second copy.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late RoomMessageProcessor processor;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_server_gift_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Everything the send path and the receive path reach for through `di`.
  setUp(() {
    di.registerSingleton<GiftBloc>(GiftBloc());
    di.registerSingleton<AlphaGiftManagerBloc>(AlphaGiftManagerBloc());
    di.registerSingleton<MyStoreBloc>(_SilentStoreBloc());
    di.registerSingleton<RoomStateManager>(RoomStateManager());

    // the gift feature takes the gift frames off the room's wire
    roomWireHandlers.clear();
    Places.clear();
    Places.register('gift.sent', roomGiftSentEntry);
    Places.register('gift.session', giftSessionEntry);
    for (final h in roomGiftWireHandlers) {
      Places.register('room.scene.wire', h);
    }

    MyDataModel.fromJson(const {'id': 42});
    RoomData.instance.room = EnterRoomModel(id: 4021, ownerId: 7);
    RoomData.instance.myCoins.value = '';
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();

    // One per room session, exactly as RtmHandler builds it — the
    // duplicate-delivery guard lives on it, so a per-delivery processor would
    // prove nothing about it.
    roomWireRouteTable.forEach(roomWireRoutes.register);
    processor = RoomMessageProcessor(
      roomId: '4021',
      userModelId: '42',
      isHost: false,
      tickerProvider: const TestVSync(),
    );
  });

  tearDown(() async {
    roomWireHandlers.clear();
    Places.clear();
    MyDataModel.getInstance().clearInstance();
    processor.dispose();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    await di.reset();
  });

  /// What the gift overlays render from. Anything in here is a gift the user
  /// is about to see; an empty queue is a user who sees nothing.
  int drawn() => GiftController().normalGiftsToShow.length;

  /// Push a frame in the exact envelope SendRoomDataJob publishes it in
  /// (`{Action, MessageContent: "<json>", FromUserId}`) through the real
  /// processor, batching timer and all.
  Future<void> deliverRawFrame(Map<String, dynamic> content) async {
    processor.onDataMessage(<String, dynamic>{
      'Action': 'SendCustomCommand',
      'MessageContent':
          jsonEncode(<String, dynamic>{'messageContent': content}),
      'FromUserId': 99,
    }, senderIdentity: null);

    // The processor batches arrivals on a 50 ms timer before it looks at them.
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  Future<void> deliverServerFrame({
    required String frameId,
    String senderId = '99',
    String coins = '8500',
  }) =>
      deliverRawFrame(<String, dynamic>{
        'message': showGifts,
        'frame_id': frameId,
        'send_id': int.parse(senderId),
        'receiver_id': const ['7'],
        'coins': coins,
        'type': 'svga',
        'showGift': 'files/gift.svga',
        'gift_price': '12.5K',
        'userGiftTP': 500,
        'giftImg': 'files/gift.png',
        'gift_id': 77,
        'num_gift': 1,
        'plural': false,
        'receiver_charisma_totals': const <String, dynamic>{},
      });

  // ===========================================================================
  group('the sender draws nothing until the backend says the coins are gone',
      () {
    test('a CONFIRMED room send still draws nothing by itself', () async {
      await _send(_RoomLikeTransport(frameId: 'f-1'));

      expect(
        drawn(),
        0,
        reason: 'the backend confirmed the charge and published the frame; '
            'until that frame arrives the sender has no more right to see the '
            'gift than anyone else in the room. The old bloc drew it here.',
      );
    });

    test('the gift appears when — and only when — the server frame arrives',
        () async {
      await _send(_RoomLikeTransport(frameId: 'f-2'));
      expect(drawn(), 0);

      await deliverServerFrame(frameId: 'f-2');

      expect(drawn(), 1,
          reason: 'the frame the backend published after the debit is what '
              'draws the gift, on the sender like on every other client');
    });

    test('a REFUSED send draws nothing, and no watchdog is left armed',
        () async {
      await _send(_RefusingTransport());
      expect(drawn(), 0);

      // Long past the watchdog window: a refusal must not self-heal into an
      // animation for a gift that was never charged.
      await Future<void>.delayed(GiftSelfHeal.instance.window * 2);
      expect(drawn(), 0,
          reason: 'nothing was charged, so there is nothing to make good');
    });

    test("the sender's balance is what the frame says, not what the phone "
        'guessed', () async {
      RoomData.instance.myCoins.value = '9000';

      await _send(_RoomLikeTransport(frameId: 'f-3'));
      expect(RoomData.instance.myCoins.value, '9000',
          reason: 'nothing local may move the balance');

      await deliverServerFrame(frameId: 'f-3', senderId: '42', coins: '8500');

      expect(RoomData.instance.myCoins.value, '8500');
      expect(int.tryParse(RoomData.instance.myCoins.value), isNotNull,
          reason: 'the affordability check on the next send parses this with '
              'int.tryParse — an abbreviated "8.5K" reads as zero and locks '
              'the sender out of every further send');
    });
  });

  // ===========================================================================
  group('the sender never pays for silence', () {
    test('a frame that never arrives is drawn by the sender itself', () async {
      await _send(_RoomLikeTransport(frameId: 'f-4', placeTotal: '12.5K'));
      expect(drawn(), 0);

      await Future<void>.delayed(
        GiftSelfHeal.instance.window + const Duration(milliseconds: 150),
      );

      expect(drawn(), 1,
          reason: 'the coins are gone; something has to be on the screen');
    });

    test('a frame that arrives late does not draw a second copy', () async {
      await _send(_RoomLikeTransport(frameId: 'f-5'));
      await Future<void>.delayed(
        GiftSelfHeal.instance.window + const Duration(milliseconds: 150),
      );
      expect(drawn(), 1);

      await deliverServerFrame(frameId: 'f-5');

      expect(drawn(), 1,
          reason: 'the sender already drew this gift; the late frame may still '
              'carry its balance and PK credit, but not a second animation');
    });

    test('the same frame delivered twice draws once', () async {
      await deliverServerFrame(frameId: 'f-6');
      await deliverServerFrame(frameId: 'f-6');

      expect(drawn(), 1,
          reason: 'the engine can hand one frame over more than once; frame_id '
              'is what makes that harmless');
    });
  });

  // ===========================================================================
  group('a place with no server frame is unchanged', () {
    test('a moment draws its gift as soon as the charge is confirmed',
        () async {
      await _send(_FeedLikeTransport());

      expect(drawn(), 1,
          reason: 'nothing is published for a moment, so the sender\'s own '
              'render is the only one there will ever be — waiting for a frame '
              'that is never coming would mean never seeing it');
    });
  });

  // ===========================================================================
  group('only a real gift frame animates', () {
    test('a charisma-only server frame draws no gift', () async {
      // What CharismaResetController and the lucky-gift credit publish: a
      // `showGifts` frame with no gift in it and, decisively, no frame_id.
      await deliverRawFrame(<String, dynamic>{
        'message': showGifts,
        'receiver_charisma_totals': <String, dynamic>{},
      });

      expect(drawn(), 0,
          reason: 'letting these through would animate a phantom gift nobody '
              'sent and nobody paid for');
    });
  });
}

// =============================================================================
// Driving the two paths
// =============================================================================

/// One send through the real bloc, awaited to completion.
Future<void> _send(GiftTransport transport) async {
  final bloc = GiftSendBloc();
  final done = bloc.stream
      .firstWhere((s) => s is GiftSendSuccess || s is GiftSendFailure);

  bloc.add(SendGiftRequested(transport: transport, request: _request()));
  await done;
  // The bloc's post-success work runs synchronously inside fold(), but give the
  // microtask queue a turn so nothing is credited to the wrong test.
  await Future<void>.delayed(Duration.zero);
  await bloc.close();
}

GiftSendRequest _request() => GiftSendRequest(
      giftId: '77',
      // Null on purpose: a gift row would send this through MostUsedTracker,
      // which wants its own Hive box and has nothing to do with what draws.
      gift: null,
      count: '1',
      unitPrice: 500,
      pickedCount: 1,
      recipientIds: const ['7'],
      recipientNames: const ['someone'],
      giftType: 'normal',
      myCoins: 9000,
    );

// =============================================================================
// Places
// =============================================================================

/// A room or a live broadcast: the backend publishes the frame, and answers
/// with its id.
class _RoomLikeTransport implements GiftTransport {
  final String frameId;
  final String? placeTotal;

  _RoomLikeTransport({required this.frameId, this.placeTotal});

  @override
  GiftSender? get customSend => send;
  ResultFuture<GiftSendReceipt> send(GiftSendRequest request) async => Right(
        GiftSendReceipt('ok', frameId: frameId, placeTotal: placeTotal),
      );

  @override
  bool get serverPublishesGiftFrame => true;

  @override
  String get placeId => '4021';
  @override
  String get ownerId => '7';
  @override
  bool get supportsLuckyGifts => true;
  @override
  bool get hasFixedRecipient => false;
  @override
  int? get luckyWinAnnounceThreshold => 2000;
  @override
  Listenable get recipientsListenable => noRecipientUpdates;
  @override
  List<GiftRecipient> currentRecipients() => const [];
  @override
  int? seatOf(String userId) => null;
  @override
  void creditLocalSend(GiftSendRequest request) {}
}

/// A moment or a reel: nothing is published for it at all.
class _FeedLikeTransport extends _RoomLikeTransport {
  _FeedLikeTransport() : super(frameId: 'unused');

  @override
  ResultFuture<GiftSendReceipt> send(GiftSendRequest request) async =>
      const Right(GiftSendReceipt('ok'));

  @override
  bool get serverPublishesGiftFrame => false;
}

/// The backend refused the send: no coins moved, no frame was published.
class _RefusingTransport extends _RoomLikeTransport {
  _RefusingTransport() : super(frameId: 'never');

  @override
  ResultFuture<GiftSendReceipt> send(GiftSendRequest request) async =>
      const Left(BadRequest('Insufficient balance, please go to recharge!'));
}

/// The balance read-back fires on every confirmed send and goes to
/// the network. Swallowed here, like the level one: what is under test is what
/// draws. That the send DOES ask for it is locked in
/// mine_balance_refreshes_after_room_gift_test.dart.
class _SilentStoreBloc extends MyStoreBloc {
  _SilentStoreBloc() : super(getMyStoreUseCase: _UnusedStoreUC());

  @override
  void add(BaseMyStoreEvent event) {}
}

class _UnusedStoreUC implements MyStoreUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
