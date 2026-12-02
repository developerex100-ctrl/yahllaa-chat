import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
import 'package:general/src/features/gift/domain/gift_affordability.dart';
import 'package:general/src/features/gift/domain/gift_combo_session.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';
import 'package:general/src/features/gift/presentation/send/gift_batch_flow.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';
import 'package:hive/hive.dart';

const _gift = GiftsEntity(id: 5, name: 'rose', price: 10, showImg: 'files/rose.svga', giftType: 'svga');

class _Seq implements GiftTransport {
  _Seq(this.answers, {this.frame = true});
  final List<Either<NetworkExceptions, GiftSendReceipt>> answers;
  final bool frame;
  final seen = <GiftSendRequest>[];

  @override
  GiftSender? get customSend => (request) async {
    seen.add(request);
    return answers[(seen.length - 1).clamp(0, answers.length - 1)];
  };
  @override
  bool get serverPublishesGiftFrame => frame;
  @override
  String get placeId => '1';
  @override
  String get ownerId => '7';
  @override
  bool get supportsLuckyGifts => false;
  @override
  bool get hasFixedRecipient => true;
  @override
  int? get luckyWinAnnounceThreshold => null;
  @override
  Listenable get recipientsListenable => noRecipientUpdates;
  @override
  List<GiftRecipient> currentRecipients() => const [];
  @override
  int? seatOf(String userId) => null;
  @override
  void creditLocalSend(GiftSendRequest request) {}
}

class _SilentStoreBloc extends MyStoreBloc {
  _SilentStoreBloc() : super(getMyStoreUseCase: _UnusedStoreUC());
  @override
  void add(BaseMyStoreEvent event) {}
}

class _UnusedStoreUC implements MyStoreUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// What the gifts box does with a combo (the box only forwards to [GiftBatchFlow]): the tap is judged on the WHOLE batch, the first tap is
/// drawn, the batch leaves as one request of `units` gifts under its own key, and the key outlives a long combo.
void main() {
  late Directory tmp;
  late GiftFrames wire;
  var clock = DateTime(2026, 11, 20, 12);

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('appgo_batch_flow');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    di.registerSingleton<MyStoreBloc>(_SilentStoreBloc());
    di.registerSingleton<GiftBloc>(GiftBloc());
    di.registerSingleton<AlphaGiftManagerBloc>(AlphaGiftManagerBloc());
    GiftController().normalGiftsToShow.clear();
    GiftController.resetLocal();
    clock = DateTime(2026, 11, 20, 12);
    GiftSelfHeal.instance = GiftSelfHeal(now: () => clock);
    MyDataModel.fromJson({'id': 42});
    wire = GiftFrames();
    Places.clear();
  });

  tearDown(() async {
    Places.clear();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance = GiftSelfHeal();
    await di.reset();
  });

  int drawn() => GiftController().normalGiftsToShow.length;

  Future<GiftSendRefusal?> flush(GiftSendBloc bloc, GiftComboBatch batch, _Seq transport, {int myCoins = 9000, List<String> to = const ['7']}) async =>
      GiftBatchFlow.flush(
        batch: batch,
        gift: _gift,
        giftId: '5',
        recipientIds: to,
        recipientNames: [for (final _ in to) 'x'],
        giftType: TypeGift.normal.value,
        myCoins: myCoins,
        transport: transport,
        bloc: bloc,
      );

  group('a tap is judged on the whole batch', () {
    test('the balance has to cover what is open PLUS the new tap, for every selected user', () {
      GiftSendRefusal? tap(int add, int open, {int to = 1, int coins = 100}) =>
          GiftBatchFlow.refuseTap(unitPrice: 10, add: add, open: open, recipientCount: to, myCoins: coins, isBag: false);

      expect(tap(1, 9), isNull, reason: '10 gifts of 10 = 100 coins: exactly enough');
      expect(tap(2, 9), GiftSendRefusal.insufficientCoins, reason: '11 gifts = 110: the open ones count, not only the new tap');
      expect(tap(1, 5, to: 2), GiftSendRefusal.insufficientCoins, reason: '6 gifts x 2 receivers = 120');
      expect(tap(1, 0, to: 0), GiftSendRefusal.noRecipient);
      expect(GiftBatchFlow.refuseTap(unitPrice: 10, add: 999, open: 999, recipientCount: 1, myCoins: 0, isBag: true), isNull, reason: 'the bag costs no coins');
    });
  });

  group('the first tap of a batch', () {
    test('draws the sender\'s own gift at once, under the key of the batch', () {
      GiftBatchFlow.start(gift: _gift, batch: const GiftComboBatch(nonce: 'b1', units: 1, taps: 1));

      expect(drawn(), 1);
      expect(GiftSelfHeal.instance.drawnLocally('b1'), isTrue);
    });
  });

  group('the batch leaves as one request', () {
    test('count is the gifts (units), never the number of taps, and the key is the batch\'s own', () async {
      final bloc = GiftSendBloc();
      final transport = _Seq([const Right(GiftSendReceipt('ok'))], frame: false);
      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess);

      final refusal = await flush(bloc, const GiftComboBatch(nonce: 'nonce-77', units: 108, taps: 3), transport);
      await done;
      await bloc.close();

      expect(refusal, isNull);
      expect(transport.seen, hasLength(1), reason: 'one request for the whole batch');
      expect(transport.seen.single.count, '108', reason: '9 + 99 gifts from 3 taps is 108 gifts, not 3');
      expect(transport.seen.single.idempotencyKey, 'nonce-77', reason: 'the key of the batch, so a repeat is charged once');
    });

    test('a batch the balance of this moment no longer covers is NOT sent, its drawing is taken back, and the refusal comes back', () async {
      final bloc = GiftSendBloc();
      GiftBatchFlow.start(gift: _gift, batch: const GiftComboBatch(nonce: 'b2', units: 5, taps: 5));
      final transport = _Seq([const Right(GiftSendReceipt('ok'))]);
      expect(drawn(), 1);

      final refusal = await flush(bloc, const GiftComboBatch(nonce: 'b2', units: 5, taps: 5), transport, myCoins: 49);
      await bloc.close();

      expect(refusal, GiftSendRefusal.insufficientCoins);
      expect(transport.seen, isEmpty);
      expect(drawn(), 0, reason: 'nothing paid, so nothing stays on the sender\'s screen');
      expect(GiftController.localCount, 0);
    });

    test('with nobody selected nothing is sent', () async {
      final bloc = GiftSendBloc();
      final transport = _Seq([const Right(GiftSendReceipt('ok'))]);
      final refusal = await flush(bloc, const GiftComboBatch(nonce: 'b3', units: 1, taps: 1), transport, to: const []);
      await bloc.close();

      expect(refusal, GiftSendRefusal.noRecipient);
      expect(transport.seen, isEmpty);
    });
  });

  group('a combo that lasts longer than the memory of the watchdog', () {
    test('31 seconds of taps: the frame of its own send is still not drawn twice, and no watchdog draws it either', () async {
      final bloc = GiftSendBloc();
      GiftBatchFlow.start(gift: _gift, batch: const GiftComboBatch(nonce: 'long', units: 1, taps: 1));
      expect(drawn(), 1);
      clock = clock.add(const Duration(seconds: 31));

      final transport = _Seq([const Right(GiftSendReceipt('ok', frameId: 'F1', placeTotal: '10'))]);
      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      await flush(bloc, const GiftComboBatch(nonce: 'long', units: 40, taps: 40), transport);
      await done;
      clock = clock.add(const Duration(seconds: 3));

      wire.handlers['showGifts']!({'frame_id': 'F1', 'send_id': '42', 'showGift': 'files/rose.svga', 'type': 'svga', 'gift_price': '10', 'client_nonce': 'long'});
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await bloc.close();

      expect(drawn(), 1, reason: 'drawn once at the first tap; neither its frame nor the watchdog drew it again');
    });
  });

  group('the sender\'s own drawings are kept only while they can still be taken back', () {
    test('a confirmed send is forgotten', () async {
      final bloc = GiftSendBloc();
      GiftBatchFlow.start(gift: _gift, batch: const GiftComboBatch(nonce: 'c1', units: 1, taps: 1));
      expect(GiftController.localCount, 1);
      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      await flush(bloc, const GiftComboBatch(nonce: 'c1', units: 1, taps: 1), _Seq([const Right(GiftSendReceipt('ok'))], frame: false));
      await done;
      await bloc.close();

      expect(GiftController.localCount, 0);
    });

    test('a combo that never gets an answer cannot grow the record without end', () {
      for (var i = 0; i < 250; i++) {
        GiftController().playLocal(pathGift: 'files/rose.svga', giftType: 'svga', nonce: 'n$i');
      }
      expect(GiftController.localCount, lessThanOrEqualTo(100));
      GiftController().normalGiftsToShow.clear();
    });
  });

  group('the way back', () {
    test('"Try again" draws the gift again and sends the same batch under the same key', () async {
      final bloc = GiftSendBloc(retryDelays: const []);
      GiftBatchFlow.start(gift: _gift, batch: const GiftComboBatch(nonce: 'r1', units: 6, taps: 2));
      final transport = _Seq([const Left(NoInternetConnection()), const Right(GiftSendReceipt('ok'))], frame: false);
      final failed = bloc.stream.firstWhere((s) => s is GiftSendFailure);

      await flush(bloc, const GiftComboBatch(nonce: 'r1', units: 6, taps: 2), transport);
      final state = await failed as GiftSendFailure;
      expect(drawn(), 0, reason: 'the failed send took its drawing back');

      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      state.retry!();
      expect(drawn(), 1, reason: 'the retry draws it again');
      await done;
      await bloc.close();

      expect(transport.seen.map((r) => r.idempotencyKey).toSet(), {'r1'});
      expect(transport.seen.map((r) => r.count).toSet(), {'6'});
    });

    test('with the real delays a send that got no answer is tried three times in all (800 ms, then 1600 ms), then fails', () async {
      final bloc = GiftSendBloc();
      final transport = _Seq([const Left(NoInternetConnection())]);
      final failed = bloc.stream.firstWhere((s) => s is GiftSendFailure);

      await flush(bloc, const GiftComboBatch(nonce: 'r2', units: 1, taps: 1), transport);
      final watch = Stopwatch()..start();
      await failed;
      await bloc.close();

      expect(transport.seen, hasLength(3));
      expect(watch.elapsed, greaterThanOrEqualTo(const Duration(milliseconds: 2000)), reason: 'it waited between the tries');
    });
  });
}
