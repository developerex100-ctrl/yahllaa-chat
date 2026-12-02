import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/network/server_error.dart';
import 'package:hive/hive.dart';
import 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_frames.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';

const _gift = GiftsEntity(id: 5, name: 'rose', price: 10, showImg: 'files/rose.svga', giftType: 'svga');

class _Transport implements GiftTransport {
  _Transport(this.answer, {this.frame = false});
  final Either<NetworkExceptions, GiftSendReceipt> answer;
  final bool frame;

  @override
  GiftSender? get customSend => (request) async => answer;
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

/// A transport whose answers come from a list, one per try; every request it sees is kept.
class _Sequence extends _Transport {
  _Sequence(this.answers) : super(answers.last);
  final List<Either<NetworkExceptions, GiftSendReceipt>> answers;
  final seen = <GiftSendRequest>[];

  @override
  GiftSender? get customSend => (request) async {
    seen.add(request);
    return answers[(seen.length - 1).clamp(0, answers.length - 1)];
  };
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

GiftSendRequest _request(String nonce) => GiftSendRequest(
  giftId: '5',
  gift: _gift,
  count: '3',
  unitPrice: 10,
  pickedCount: 3,
  recipientIds: const ['7'],
  recipientNames: const ['someone'],
  giftType: TypeGift.normal.value,
  myCoins: 9000,
  idempotencyKey: nonce,
);

void main() {
  late GiftFrames wire;
  late Directory tmp;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('appgo_instant_send');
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
    GiftSelfHeal.instance.reset();
    MyDataModel.fromJson({'id': 42});
    wire = GiftFrames();
    Places.clear();
  });

  tearDown(() async {
    Places.clear();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    await di.reset();
  });

  int drawn() => GiftController().normalGiftsToShow.length;

  group('the sender sees its own gift at the tap, the frame of the same send does not draw it again', () {
    test('the tap draws it once, under the send key', () {
      GiftSendBloc.drawForSender(_gift, 'k1');

      expect(drawn(), 1);
      expect(GiftSelfHeal.instance.drawnLocally('k1'), isTrue);
    });

    test('the frame carrying the same client_nonce is not drawn; one with another nonce, or none, is', () {
      GiftSendBloc.drawForSender(_gift, 'k1');

      wire.handlers['showGifts']!({'frame_id': 'f1', 'send_id': '42', 'showGift': 'files/rose.svga', 'type': 'svga', 'gift_price': '10', 'client_nonce': 'k1'});
      expect(drawn(), 1, reason: 'the same send: already drawn at the tap');

      wire.handlers['showGifts']!({'frame_id': 'f2', 'send_id': '9', 'showGift': 'files/rose.svga', 'type': 'svga', 'gift_price': '10', 'client_nonce': 'other'});
      expect(drawn(), 2, reason: 'another send of somebody else draws');

      wire.handlers['showGifts']!({'frame_id': 'f3', 'send_id': '9', 'showGift': 'files/rose.svga', 'type': 'svga', 'gift_price': '10'});
      expect(drawn(), 3, reason: 'an old server that sends no nonce: it draws, as it always did');
    });

    test('the frame of a send drawn at the tap still announces its credits (balance, PK): only the drawing is skipped', () {
      final announced = <PlaceContext>[];
      Places.register(giftSentPlace, PlaceEntry(id: 'rec', data: {'handle': (PlaceContext c) => announced.add(c)}));
      GiftSendBloc.drawForSender(_gift, 'k1');

      wire.handlers['showGifts']!({'frame_id': 'f1', 'send_id': '42', 'receiver_id': [7], 'userGiftTP': 30, 'coins': '970', 'showGift': 'x', 'type': 'svga', 'client_nonce': 'k1'});

      expect(announced, hasLength(1));
      expect(announced.single.get<String>('myCoins'), '970');
    });
  });

  group('a send the server refuses takes the sender\'s own gift back', () {
    test('the refusal removes a gift still waiting, and tells why', () async {
      final bloc = GiftSendBloc();
      GiftSendBloc.drawForSender(_gift, 'k2a');
      GiftSendBloc.drawForSender(_gift, 'k2b');
      GiftSendBloc.drawForSender(_gift, 'k2');
      expect(drawn(), 3, reason: 'two play, the third waits');
      final failed = bloc.stream.firstWhere((s) => s is GiftSendFailure);

      bloc.add(SendGiftRequested(transport: _Transport(const Left(NetworkExceptions(server: ServerError(code: 'gift.refused', message: 'Not enough coins')))), request: _request('k2')));
      final state = await failed as GiftSendFailure;
      await bloc.close();

      expect(state.error, 'Not enough coins', reason: 'the sender is told why');
      expect(drawn(), 2, reason: 'the refused one is gone, the others stay');
    });

    test('a refusal of a gift that is already playing hides it', () async {
      final bloc = GiftSendBloc();
      GiftSendBloc.drawForSender(_gift, 'k3');
      await Future<void>.delayed(Duration.zero);
      expect(di<GiftBloc>().state.isShowGift, isTrue, reason: 'it started playing');
      final failed = bloc.stream.firstWhere((s) => s is GiftSendFailure);

      bloc.add(SendGiftRequested(transport: _Transport(const Left(NetworkExceptions(server: ServerError(code: 'gift.refused', message: 'Not enough coins')))), request: _request('k3')));
      await failed;
      await Future<void>.delayed(Duration.zero);
      await bloc.close();

      expect(di<GiftBloc>().state.isShowGift, isFalse);
      expect(drawn(), 0);
    });
  });

  group('a confirmed send whose gift was drawn at the tap', () {
    test('arms no watchdog and draws nothing more, and sets the place total from the answer', () async {
      final bloc = GiftSendBloc();
      GiftSendBloc.drawForSender(_gift, 'k4');
      final ok = bloc.stream.firstWhere((s) => s is GiftSendSuccess);

      bloc.add(SendGiftRequested(
        transport: _Transport(const Right(GiftSendReceipt('ok', frameId: 'f9', placeTotal: '900')), frame: true),
        request: _request('k4'),
      ));
      await ok;
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await bloc.close();

      expect(drawn(), 1, reason: 'the watchdog window (700 ms) passed: nothing was drawn a second time');
      expect(di<GiftBloc>().state.price, '900');
    });

    test('while a send that was NOT drawn at the tap still arms the watchdog (an old caller)', () async {
      final bloc = GiftSendBloc();
      final ok = bloc.stream.firstWhere((s) => s is GiftSendSuccess);

      bloc.add(SendGiftRequested(
        transport: _Transport(const Right(GiftSendReceipt('ok', frameId: 'f10', placeTotal: '900')), frame: true),
        request: _request('k5'),
      ));
      await ok;
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await bloc.close();

      expect(drawn(), 1, reason: 'the frame never came: the watchdog drew it');
    });
  });

  group('a tap is never lost to the network', () {
    const quick = [Duration(milliseconds: 1), Duration(milliseconds: 1)];

    test('a send that got no answer goes again under the SAME key, and the sender gets the success', () async {
      final bloc = GiftSendBloc(retryDelays: quick);
      final transport = _Sequence([const Left(NoInternetConnection()), const Left(NoInternetConnection()), const Right(GiftSendReceipt('ok'))]);
      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess || s is GiftSendFailure);

      bloc.add(SendGiftRequested(transport: transport, request: _request('kr')));
      final state = await done;
      await bloc.close();

      expect(state, isA<GiftSendSuccess>());
      expect(transport.seen, hasLength(3));
      expect(transport.seen.map((r) => r.idempotencyKey).toSet(), {'kr'}, reason: 'one key for every try: the server charges once');
    });

    test('when every try fails the sender is told, after the tries and not before', () async {
      final bloc = GiftSendBloc(retryDelays: quick);
      GiftSendBloc.drawForSender(_gift, 'kf');
      final transport = _Sequence([const Left(NoInternetConnection())]);
      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess || s is GiftSendFailure);

      bloc.add(SendGiftRequested(transport: transport, request: _request('kf')));
      final state = await done;
      await bloc.close();

      expect(state, isA<GiftSendFailure>());
      expect((state as GiftSendFailure).error, isNotEmpty, reason: 'a clear message, never an empty toast');
      expect(transport.seen, hasLength(3), reason: 'the first try and two more');
    });

    test('when every try fails the failure carries a retry that sends the SAME batch under the SAME key; a refusal carries none', () async {
      final bloc = GiftSendBloc(retryDelays: const []);
      final transport = _Sequence([const Left(NoInternetConnection()), const Right(GiftSendReceipt('ok'))]);
      final failed = bloc.stream.firstWhere((s) => s is GiftSendFailure);

      bloc.add(SendGiftRequested(transport: transport, request: _request('kt')));
      final state = await failed as GiftSendFailure;
      expect(state.retry, isNotNull);

      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      state.retry!();
      await done;
      await bloc.close();

      expect(transport.seen, hasLength(2));
      expect(transport.seen.map((r) => r.idempotencyKey).toSet(), {'kt'});
      expect(transport.seen.map((r) => r.count).toSet(), {'3'});

      final refusing = GiftSendBloc(retryDelays: const []);
      final refused = refusing.stream.firstWhere((s) => s is GiftSendFailure);
      refusing.add(SendGiftRequested(
        transport: _Sequence([const Left(NetworkExceptions(server: ServerError(code: 'gift.refused', message: 'Not enough coins')))]),
        request: _request('kz'),
      ));
      expect((await refused as GiftSendFailure).retry, isNull);
      await refusing.close();
    });

    test('a refusal from the server is final: one try, no retry', () async {
      final bloc = GiftSendBloc(retryDelays: quick);
      final transport = _Sequence([const Left(NetworkExceptions(server: ServerError(code: 'gift.refused', message: 'Not enough coins')))]);
      final done = bloc.stream.firstWhere((s) => s is GiftSendFailure);

      bloc.add(SendGiftRequested(transport: transport, request: _request('kx')));
      await done;
      await bloc.close();

      expect(transport.seen, hasLength(1));
    });
  });

  group('there is no "please wait" for a send', () {
    test('no gift file asks for the loading toast', () {
      final offenders = <String>[];
      for (final f in Directory('lib/src/features/gift').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final text = f.readAsStringSync();
        if (RegExp(r'AppToast\.show\([^)]*loading:\s*true').hasMatch(text) || text.contains('pleaseWait_')) offenders.add(f.path);
      }
      expect(offenders, isEmpty);
    });
  });
}
