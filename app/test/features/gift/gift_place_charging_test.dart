import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/reels/domain/reel_params.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/lucky_gift/data/lucky_gift_remote.dart';
import 'package:general/src/features/lucky_gift/domain/use_case/send_lucky_gift_uc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';
import 'package:general/src/features/live/engine/models/stream_model.dart' as live_core;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/live/presentation/live_gift_transport.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';
import 'package:general/src/features/moment/domain/repository/base_moment_repository.dart';
import 'package:general/src/features/moment/domain/usecases/send_gift_moment_us.dart';
import 'package:general/src/features/moment/presentation/moment_gift_transport.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/reels/domain/base_repo/reels_base_repo.dart';
import 'package:general/src/features/reels/domain/use_case/send_gift_reel_use_case.dart';
import 'package:general/src/features/reels/presentation/reel_gift_transport.dart';
import 'package:general/src/features/gift/data/model/send_gift_model.dart';
import 'package:general/src/features/lucky_gift/presentation/controller/lucky_gift_service.dart';
import 'package:general/src/features/room/presentation/gifts/transport/room_gift_transport.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_user_only.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_event.dart';
import 'package:general/src/features/lucky_gift/presentation/controller/lucky_gift_controller.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_bloc.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/room/room.dart';

/// WHERE THE MONEY IS CHARGED.
///
/// One gift sheet serves four surfaces now — the audio room, the live
/// broadcast, a moment and a reel — and the place id it sends is written by the
/// backend into `gift_logs`, `fair_luck_transactions`, the room session
/// counter, room charisma, room boom and room level XP. A wrong id there
/// credits money and progression to a place the sender is not in.
///
/// The rule pinned here is one sentence: **the place comes from the sheet's
/// [GiftTransport], never from room state.** Every test holds the audio-room
/// singleton in one of the two states it is really observed in, and asserts the
/// send still goes where the sheet was opened:
///
///  * STALE — `RoomData.instance.room` is deliberately kept after room exit
///    (see the comment on its backing field), so it names the PREVIOUS room.
///  * BLANK — `runCriticalCleanup` assigns `EnterRoomModel()` on every room
///    switch, whose `id` is null, and `"${null}"` is the four-character string
///    `"null"` — which is what a global read actually put on the wire.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The audio-room singleton right after `runCriticalCleanup`.
  void blankAudioRoomSingleton() {
    RoomData.instance.room = EnterRoomModel();
  }

  /// The audio-room singleton after leaving room 999.
  void staleAudioRoomSingleton({String? luckyGiftCoins}) {
    RoomData.instance.room =
        EnterRoomModel(id: 999, luckyGiftCoins: luckyGiftCoins);
  }

  setUp(() {
    blankAudioRoomSingleton();
    LiveRoomData.instance.reset();
    GiftSurfaceImpl.register();
  });

  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  // ===========================================================================
  group('a normal send is charged to the surface the sheet was opened over',
      () {
    test('audio room: the room endpoint gets the transport id, not RoomData',
        () async {
      final uc = _RecordingRoomSendUC();
      di.registerSingleton<SendGiftUC>(uc);
      staleAudioRoomSingleton();

      await _sendVia(_t(const RoomGiftTransport(placeId: '4021', ownerId: '7')), _request());

      expect(RoomData.instance.room.id.toString(), '999',
          reason: 'the singleton must really be holding the other room');
      expect(uc.calls.single.placeId, '4021');
    });

    test('audio room: a blanked singleton cannot leak the string "null"',
        () async {
      final uc = _RecordingRoomSendUC();
      di.registerSingleton<SendGiftUC>(uc);
      blankAudioRoomSingleton();

      await _sendVia(_t(const RoomGiftTransport(placeId: '4021', ownerId: '7')), _request());

      expect(RoomData.instance.room.id.toString(), 'null',
          reason: 'this is the value a global read would have sent');
      expect(uc.calls.single.placeId, '4021');
    });

    test('live broadcast: the same endpoint, the live id', () async {
      final uc = _RecordingRoomSendUC();
      di.registerSingleton<SendGiftUC>(uc);
      staleAudioRoomSingleton();

      await _sendVia(_t(const LiveGiftTransport(placeId: '88123', ownerId: '7')), _request());

      expect(uc.calls.single.placeId, '88123');
    });

    test('moment: its own endpoint, its own id', () async {
      final uc = _RecordingMomentSendUC();
      di.registerSingleton<SendGiftMomentUsGiftUC>(uc);
      staleAudioRoomSingleton();

      await _sendVia(_t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7')), _request());

      expect(uc.calls.single.momentID, 'moment-55');
    });

    test('reel: its own endpoint, its own id', () async {
      final uc = _RecordingReelSendUC();
      di.registerSingleton<SendGiftReelUseCase>(uc);
      staleAudioRoomSingleton();

      await _sendVia(_t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7')), _request());

      expect(uc.calls.single.reelId, 'reel-31');
    });

    test('a bag send goes to the same place, only the flag changes', () async {
      final uc = _RecordingRoomSendUC();
      di.registerSingleton<SendGiftUC>(uc);
      staleAudioRoomSingleton();

      await _sendVia(_t(const RoomGiftTransport(placeId: '4021', ownerId: '7')), _request(giftType: 'bag'));

      expect(uc.calls.single.placeId, '4021');
      expect(uc.calls.single.giftType, TypeGift.bag.value);
    });
  });

  // ===========================================================================
  group('a lucky send is charged to the surface too', () {
    late _RecordingBannerBloc banner;

    setUp(() {
      banner = _RecordingBannerBloc();
      di.registerSingleton<LuckyGiftBannerBloc>(banner);
      di.registerSingleton<GiftBloc>(GiftBloc());
      // A gift picked in the sheet, one recipient selected, two taps pending.
      di<GiftBloc>().add(const ChangeGiftDataEvent(
          giftId: 77, numOfGift: 1, giftPrice: 5, categoryId: 1));
      GiftUserOnly.userSelected = '42';
      GiftBottomBar.numberOfGift.value = 3;
      LuckyGiftController.instance.numOfRequest = 2;
      LuckyGiftService.instance.startCombo();
    });

    tearDown(() {
      GiftUserOnly.userSelected = '';
      GiftUser.userSelected.value.clear();
      LuckyGiftController.instance.numOfRequest = 0;
      LuckyGiftService.instance.startCombo();
    });

    /// The one send the service is expected to emit, unwrapped.
    SendLuckyGiftEvent sentEvent() =>
        banner.seen.whereType<SendLuckyGiftEvent>().single;

    test('the live broadcast charges its own id while RoomData holds another',
        () async {
      staleAudioRoomSingleton();
      await pumpEventQueue();

      LuckyGiftService.instance.sendGift(
        transport: _StubTransport(placeId: '88123', announceThreshold: 2000),
      );

      expect(RoomData.instance.room.id.toString(), '999');
      expect(sentEvent().placeId, '88123');
    });

    test('a blanked singleton cannot leak the string "null" into a lucky send',
        () async {
      blankAudioRoomSingleton();
      await pumpEventQueue();

      LuckyGiftService.instance.sendGift(
        transport: _StubTransport(placeId: '4021', announceThreshold: 2000),
      );

      expect(RoomData.instance.room.id.toString(), 'null');
      expect(sentEvent().placeId, '4021');
    });

    test('the announce threshold rides the send, from the same transport',
        () async {
      staleAudioRoomSingleton(luckyGiftCoins: '500');
      await pumpEventQueue();

      LuckyGiftService.instance.sendGift(
        transport: _StubTransport(placeId: '88123', announceThreshold: 2000),
      );

      expect(sentEvent().announceThreshold, 2000,
          reason: 'the surface said 2000 while RoomData said 500');
    });

    test('a surface with no threshold sends null, never 0', () async {
      staleAudioRoomSingleton(luckyGiftCoins: '500');
      await pumpEventQueue();

      LuckyGiftService.instance.sendGift(
        transport: _StubTransport(placeId: '88123', announceThreshold: null),
      );

      // null and 0 are opposite instructions: null announces nothing, 0
      // announces every single win, because every win clears `>= 0`.
      expect(sentEvent().announceThreshold, isNull);
      expect(sentEvent().announceThreshold, isNot(0));
    });

    test('nothing is charged when no recipient is selected', () async {
      GiftUserOnly.userSelected = '';
      GiftUser.userSelected.value.clear();
      LuckyGiftController.instance.numOfRequest = 2;
      await pumpEventQueue();

      LuckyGiftService.instance.sendGift(
        transport: _StubTransport(placeId: '4021', announceThreshold: 2000),
      );

      expect(banner.seen.whereType<SendLuckyGiftEvent>(), isEmpty);
      expect(LuckyGiftController.instance.numOfRequest, 0,
          reason: 'the pending taps must be dropped, not left to re-fire');
    });

    test('the recipient is frozen for the whole combo', () async {
      staleAudioRoomSingleton();
      await pumpEventQueue();
      final transport =
          _StubTransport(placeId: '4021', announceThreshold: 2000);

      LuckyGiftService.instance.sendGift(transport: transport);

      // The sender re-picks mid-combo. Every later flush of the SAME combo must
      // still go to who it started with — the money already left for them.
      GiftUserOnly.userSelected = '99';
      LuckyGiftController.instance.numOfRequest = 1;
      LuckyGiftService.instance.sendGift(transport: transport);

      final sends = banner.seen.whereType<SendLuckyGiftEvent>().toList();
      expect(sends, hasLength(2));
      expect(sends.map((e) => e.toUid), everyElement('42'));
    });

    test('each flush carries its own idempotency nonce', () async {
      staleAudioRoomSingleton();
      await pumpEventQueue();
      final transport =
          _StubTransport(placeId: '4021', announceThreshold: 2000);

      LuckyGiftService.instance.sendGift(transport: transport);
      LuckyGiftController.instance.numOfRequest = 1;
      LuckyGiftService.instance.sendGift(transport: transport);

      final nonces =
          banner.seen.whereType<SendLuckyGiftEvent>().map((e) => e.nonce);
      expect(nonces, hasLength(2));
      expect(nonces.whereType<String>(), hasLength(2));
      expect(nonces.toSet(), hasLength(2),
          reason: 'a shared nonce would make the backend dedup a real flush');
    });
  });

  // ===========================================================================
  group('the announce threshold is read from the surface that received it', () {
    test('the live reads LiveRoomData, not the audio singleton', () {
      // Exactly the shape the bug had: the admin setting reached the LIVE
      // enter-room response, while the audio singleton — built by GoLiveFlow
      // from the home-list entity — never carries the field at all.
      staleAudioRoomSingleton(luckyGiftCoins: '500');
      LiveRoomData.instance.room = live_core.StreamModel(streamId: 88123);

      const live = LiveGiftTransport(placeId: '88123', ownerId: '7');

      expect(live.luckyWinAnnounceThreshold, isNull);
      expect(live.luckyWinAnnounceThreshold, isNot(0),
          reason: 'zero is "announce every win" — the reported bug');
      expect(live.luckyWinAnnounceThreshold, isNot(500),
          reason: 'the other place setting must not reach this one');
    });

    test('a live nobody told the threshold to announces nothing, not everything',
        () {
      // The exact reported shape: GoLiveFlow builds the audio singleton from
      // the home-list entity, which has no `lucky_gift_coins` field at all. A
      // global read found null, `?? "0"` made it zero, and `winCoins >= 0` is
      // true for every win — so every win in every live cleared the bar.
      RoomData.instance.room = EnterRoomModel(id: 999);
      LiveRoomData.instance.room = live_core.StreamModel(streamId: 88123);

      const live = LiveGiftTransport(placeId: '88123', ownerId: '7');

      expect(live.luckyWinAnnounceThreshold, isNull);
      expect(live.luckyWinAnnounceThreshold, isNot(0));
    });

    test('the live reads its own setting when it has one', () {
      staleAudioRoomSingleton(luckyGiftCoins: '500');
      LiveRoomData.instance.room =
          live_core.StreamModel(streamId: 88123, extras: {'lucky_gift_coins': '2000'});

      expect(
        _t(const LiveGiftTransport(placeId: '88123', ownerId: '7'))
            .luckyWinAnnounceThreshold,
        2000,
      );
    });

    test('the audio room reads its own enter-room response', () {
      staleAudioRoomSingleton(luckyGiftCoins: '2000');

      expect(
        _t(const RoomGiftTransport(placeId: '999', ownerId: '7'))
            .luckyWinAnnounceThreshold,
        2000,
      );
    });

    test('a non-numeric setting is null, not a crash and not zero', () {
      staleAudioRoomSingleton(luckyGiftCoins: 'off');

      expect(
        _t(const RoomGiftTransport(placeId: '999', ownerId: '7'))
            .luckyWinAnnounceThreshold,
        isNull,
      );
    });

    test('a surface with no lucky gifts announces nothing', () {
      staleAudioRoomSingleton(luckyGiftCoins: '2000');

      expect(
        _t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7'))
            .luckyWinAnnounceThreshold,
        isNull,
      );
      expect(
        _t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7'))
            .luckyWinAnnounceThreshold,
        isNull,
      );
    });
  });
}

// =============================================================================
// Fixtures
// =============================================================================

GiftSendRequest _request({String giftType = 'normal'}) => GiftSendRequest(
      giftId: '77',
      gift: null,
      count: '3',
      unitPrice: 5,
      pickedCount: 3,
      recipientIds: const ['42'],
      recipientNames: const ['someone'],
      giftType: giftType,
      myCoins: 100000,
    );

/// A transport that answers only what the lucky path asks of it, so a failure
/// can only mean the path read something other than the transport.
class _StubTransport implements GiftTransport {
  @override
  final String placeId;
  @override
  final int? luckyWinAnnounceThreshold;

  _StubTransport({
    required this.placeId,
    required int? announceThreshold,
  }) : luckyWinAnnounceThreshold = announceThreshold;

  @override
  String get ownerId => '7';
  @override
  bool get supportsLuckyGifts => true;
  @override
  bool get hasFixedRecipient => false;
  @override
  Listenable get recipientsListenable => noRecipientUpdates;
  @override
  List<GiftRecipient> currentRecipients() => const [];
  @override
  int? seatOf(String userId) => null;
  @override
  GiftSender? get customSend => null;
  @override
  bool get serverPublishesGiftFrame => true;
  @override
  void creditLocalSend(GiftSendRequest request) {}
}

/// Records the events the service emits instead of running them: the real
/// handler goes to the network, and what is under test is the event.
class _RecordingBannerBloc extends LuckyGiftBannerBloc {
  _RecordingBannerBloc()
      : super(sendLuckyGiftUc: SendLuckyGiftUC(_UnusedLuckyRepo()));

  final List<BaseLuckyGiftBannerEvent> seen = [];

  @override
  void add(BaseLuckyGiftBannerEvent event) => seen.add(event);
}

class _RecordingRoomSendUC extends SendGiftUC {
  _RecordingRoomSendUC() : super(_UnusedRoomRepo());

  final List<GiftParameter> calls = [];

  @override
  ResultFuture<BaseResponse<SendGiftModel>> call(GiftParameter params) async {
    calls.add(params);
    return const Right(
      BaseResponse<SendGiftModel>(success: true, message: 'ok', data: null),
    );
  }
}

class _RecordingMomentSendUC extends SendGiftMomentUsGiftUC {
  _RecordingMomentSendUC() : super(baseMomentRepository: _UnusedMomentRepo());

  final List<SendGiftMomentParameter> calls = [];

  @override
  ResultFuture<String> call(SendGiftMomentParameter params) async {
    calls.add(params);
    return const Right('ok');
  }
}

class _RecordingReelSendUC extends SendGiftReelUseCase {
  _RecordingReelSendUC() : super(baseRepositoryReels: _UnusedReelsRepo());

  final List<SendGiftReelParameter> calls = [];

  @override
  ResultFuture<BaseResponse<String>> call(SendGiftReelParameter params) async {
    calls.add(params);
    return const Right(
      BaseResponse<String>(success: true, message: 'ok', data: 'ok'),
    );
  }
}

/// Repositories the recording use cases never reach: every `call` above is
/// overridden, so touching one of these is itself the failure.
class _UnusedLuckyRepo implements LuckyGiftRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('the network was reached: ${invocation.memberName}');
}

class _UnusedRoomRepo implements GiftRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('the network was reached: ${invocation.memberName}');
}

class _UnusedMomentRepo implements BaseMomentRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('the network was reached: ${invocation.memberName}');
}

class _UnusedReelsRepo implements ReelsBaseRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('the network was reached: ${invocation.memberName}');
}

/// One send through the real GiftSendBloc, exactly as the gift sheet does it,
/// awaited to completion: the bloc decides where the call goes.
Future<void> _sendVia(GiftTransport t, GiftSendRequest r) async {
  if (!di.isRegistered<GiftBloc>()) di.registerSingleton<GiftBloc>(GiftBloc());
  final bloc = GiftSendBloc();
  final done = bloc.stream
      .firstWhere((s) => s is GiftSendSuccess || s is GiftSendFailure);
  bloc.add(SendGiftRequested(transport: t, request: r));
  await done;
  await Future<void>.delayed(Duration.zero);
  await bloc.close();
}

/// The gift feature's transport over the values the place hands it.
GiftTransport _t(Object surface) =>
    PlaceGiftTransport((surface as dynamic).values as Map<String, Object?>);
