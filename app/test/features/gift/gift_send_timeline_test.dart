import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
import 'package:general/src/features/gift/domain/gift_combo.dart';
import 'package:general/src/features/gift/domain/gift_combo_session.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/normal_candy.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';
import 'package:hive/hive.dart';

const _gift = GiftsEntity(id: 5, name: 'rose', price: 10, showImg: 'files/rose.svga', giftType: 'svga');

/// The app's part of a gift send, timed: from the press of Send to the request leaving (the transport call, where `dio.post` is the next
/// line), to the sender's own animation starting, and from the answer to the bloc state. The server's time is not in here.
class _Timed implements GiftTransport {
  _Timed(this.watch);
  final Stopwatch watch;
  Duration? requestLeft;

  @override
  GiftSender? get customSend => (request) async {
    requestLeft ??= watch.elapsed;
    return const Right(GiftSendReceipt('ok', frameId: 'f', placeTotal: '10'));
  };
  @override
  bool get serverPublishesGiftFrame => true;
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

void main() {
  late Directory tmp;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('appgo_timeline');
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
    Places.clear();
  });

  tearDown(() async {
    Places.clear();
    GiftController().normalGiftsToShow.clear();
    GiftSelfHeal.instance.reset();
    GiftCombo.applyFromJson({'normal_delay_ms': 1000, 'lucky_session_ms': 3000});
    await di.reset();
  });

  testWidgets('with no combo window the request leaves and the gift starts in the frame of the press', (tester) async {
    GiftCombo.applyFromJson({'normal_delay_ms': 0, 'lucky_session_ms': 3000});
    await tester.runAsync(() async {
      final watch = Stopwatch();
      final transport = _Timed(watch);
      final bloc = GiftSendBloc();
      Duration? drawn;
      Duration? answered;

      final candy = NormalCandy(
        onStart: (batch) {
          drawn = watch.elapsed;
          GiftSendBloc.drawForSender(_gift, batch.nonce);
        },
        onFlush: (batch) {
          bloc.add(SendGiftRequested(
            transport: transport,
            request: GiftSendRequest(
              giftId: '5', gift: _gift, count: '${batch.units}', unitPrice: 10, pickedCount: 1,
              recipientIds: const ['7'], recipientNames: const ['x'], giftType: TypeGift.normal.value, myCoins: 9000,
              idempotencyKey: batch.nonce,
            ),
          ));
        },
        picked: () => 1,
        accept: (add, open) => true,
        closesSheetAfterCombo: false,
        gradientColors: const [Color(0xFFFFD700)],
      );

      final firstAnswer = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      watch.start();
      await tester.pumpWidget(ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => MaterialApp(home: Scaffold(body: candy))));
      await tester.pump(Duration.zero);
      await firstAnswer;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final cold = transport.requestLeft;
      final coldDrawn = drawn;

      // the same press again, warm: this is what the sender feels on every tap after the first
      GiftController().normalGiftsToShow.clear();
      di<GiftBloc>().add(const ShowGiftsEvent(isShowGift: false, pathGift: '', giftType: ShowGiftType.svga));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      transport.requestLeft = null;
      drawn = null;
      final secondAnswer = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      watch
        ..reset()
        ..start();
      await tester.tap(find.byType(InkWell));
      final pressed = watch.elapsed;
      await Future<void>.delayed(Duration.zero);
      final playing = di<GiftBloc>().state.isShowGift ? watch.elapsed : null;
      await secondAnswer;
      answered = watch.elapsed;
      final left = transport.requestLeft;
      await bloc.close();

      // ignore: avoid_print
      print('TIMELINE cold (first press, includes mounting the test widget): drawn=${coldDrawn?.inMicroseconds}us request left=${cold?.inMicroseconds}us');
      // ignore: avoid_print
      print('TIMELINE warm press, window 0: press handled=${pressed.inMicroseconds}us, own gift drawn(queued)=${drawn?.inMicroseconds}us, '
          'request left=${left?.inMicroseconds}us, gift state playing=${playing?.inMicroseconds}us, answer->bloc state=${left == null ? 'n/a' : (answered! - left).inMicroseconds}us');
      // The clock starts when the press handler runs (the gesture dispatch of the test harness before it is not the app's).
      expect(drawn, isNotNull);
      expect(left, isNotNull, reason: 'the request left');
      expect(left! - drawn!, lessThan(const Duration(milliseconds: 16)), reason: 'the request leaves inside one frame of the press');
      expect(playing, isNotNull, reason: 'the own gift is playing in the same frame');
      expect(playing! - drawn!, lessThan(const Duration(milliseconds: 16)));
      // ignore: avoid_print
      print('TIMELINE from the press handler: request left +${(left - drawn!).inMicroseconds}us, own gift playing +${(playing - drawn!).inMicroseconds}us');
    });
  });

  test('with a window of 4 s the first press draws the gift at once and the request waits for the window, nothing else', () {
    var drawnAt = -1;
    var flushedAt = -1;
    final watch = Stopwatch()..start();
    final s = GiftComboSession(
      delay: () => const Duration(seconds: 4),
      onStart: (b) {
        drawnAt = watch.elapsedMicroseconds;
        GiftSendBloc.drawForSender(_gift, b.nonce);
      },
      onFlush: (b) => flushedAt = watch.elapsedMicroseconds,
    );
    s.tap(1);

    expect(drawnAt, lessThan(16000), reason: 'the drawing starts inside the press (microseconds), not after the window');
    expect(flushedAt, -1, reason: 'the request is held for the panel window, that is the combo');
    s.dispose();
    expect(flushedAt, greaterThan(-1));
    // ignore: avoid_print
    print('TIMELINE window 4s: gift drawn ${drawnAt}us after the press; request leaves at the end of the window (or the sheet closing)');
  });
}
