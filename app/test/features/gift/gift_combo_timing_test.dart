import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/lucky_gift/data/lucky_gift_remote.dart';
import 'package:general/src/features/lucky_gift/domain/use_case/send_lucky_gift_uc.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_combo.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/lucky_gift/presentation/view/component/lucky_gift/lucky_candy.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_user_only.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/normal_candy.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_event.dart';
import 'package:general/src/features/lucky_gift/presentation/controller/lucky_gift_controller.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_bloc.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_manager/lucky_gift_anaimation_manager_event.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_bloc.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/room/room.dart';

/// THE TWO COMBO CLOCKS.
///
/// They look alike and are not, and calling them both "the combo window" once
/// was enough to flatten the difference — the lucky session was cut from three
/// seconds to one, which did not shorten a wait, it shortened how long the
/// sender was allowed to keep tapping.
///
///   * A NORMAL gift has a SEND DELAY. Nothing leaves while it runs; each tap
///     restarts it and adds to the batch, and the whole batch goes when it
///     expires. So the duration is literally how long the sender waits to see
///     their gift — and a zero delay means the gift leaves on the tap.
///
///   * A LUCKY run has a SESSION LENGTH. Sending does NOT wait for it: taps
///     accumulate and are flushed to the server continuously, so the gift is
///     already on its way while the sender is still tapping. What it controls
///     is how long the lucky panel stays open after the last tap.
///
/// Both are asserted here by observing what actually leaves and when, not by
/// reading the constants back.
void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_gift_combo_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  const oneFrame = Duration(milliseconds: 1);

  // ===========================================================================
  group('a normal gift waits the send delay, and exactly that', () {
    Future<List<int?>> pumpCandy(WidgetTester tester) async {
      final sent = <int?>[];
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: NormalCandy(
                onStart: (_) {}, onFlush: (b) => sent.add(b.units), picked: () => 1, accept: (_, __) => true,
                // A room keeps its own screen behind the sheet; a feed place is
                // the screen. Off here so the combo never reaches a Navigator.
                closesSheetAfterCombo: false,
                gradientColors: const [Color(0xFFFFD700)],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return sent;
    }

    testWidgets('nothing leaves before the delay is up', (tester) async {
      final sent = await pumpCandy(tester);

      await tester.pump(GiftCombo.normalSendDelay - oneFrame);

      expect(sent, isEmpty);

      await tester.pump(GiftCombo.normalSendDelay);
    });

    testWidgets('the batch leaves the moment the delay is up', (tester) async {
      final sent = await pumpCandy(tester);

      await tester.pump(GiftCombo.normalSendDelay + oneFrame);

      // One send, for one tap-equivalent. A zero delay is therefore an
      // immediate send: the delay is the ONLY thing holding the gift back.
      expect(sent, [1]);
    });

    testWidgets('every tap restarts the delay and joins the same send',
        (tester) async {
      final sent = await pumpCandy(tester);
      final half = GiftCombo.normalSendDelay ~/ 2;

      await tester.pump(half);
      await tester.tap(find.byType(InkWell));
      await tester.pump();

      // The original deadline has now passed, but the tap moved it.
      await tester.pump(GiftCombo.normalSendDelay - half);
      expect(sent, isEmpty, reason: 'the tap restarted the wait');

      await tester.pump(half + oneFrame);
      expect(sent, [2],
          reason: 'two taps, ONE send carrying the combo multiplier');
    });

    testWidgets('closing the sheet mid-wait still sends what was accumulated',
        (tester) async {
      final sent = await pumpCandy(tester);

      await tester.tap(find.byType(InkWell));
      await tester.pump();
      // Torn down before the delay expires: the sender tapped, so the gift is
      // owed. It goes out from dispose rather than being dropped.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(sent, [2]);
    });
  });

  // ===========================================================================
  group('a lucky run is a session, not a delay', () {
    late _RecordingBannerBloc banner;
    late _RecordingAnimationBloc animation;

    setUp(() {
      banner = _RecordingBannerBloc();
      animation = _RecordingAnimationBloc();
      di.registerSingleton<LuckyGiftBannerBloc>(banner);
      di.registerSingleton<LuckyGiftAnaimationManagerBloc>(animation);
      di.registerSingleton<GiftBloc>(GiftBloc());
      di<GiftBloc>().add(const ChangeGiftDataEvent(
          giftId: 77, numOfGift: 1, giftPrice: 5, categoryId: 1));

      RoomData.instance.room = EnterRoomModel(id: 999);
      GiftUserOnly.userSelected = '42';
      GiftBottomBar.numberOfGift.value = 1;
      LuckyGiftController.instance.numOfRequest = 0;
      GiftCombo.active.value = TypeCandy.luckyCandy;
    });

    tearDown(() async {
      GiftUserOnly.userSelected = '';
      GiftUser.userSelected.value.clear();
      LuckyGiftController.instance.numOfRequest = 0;
      GiftCombo.active.value = TypeCandy.non;
      await di.reset();
    });

    Future<void> pumpCandy(WidgetTester tester, {int? seatNumber = 4}) async {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: LuckyCandy(
                transport: _SeatStub(seatNumber),
                showData: true,
                gradientColors: const [Color(0xFFFFD700)],
              ),
            ),
          ),
        ),
      );
      // Twice: the first frame builds ScreenUtilInit, the second the candy.
      await tester.pump();
      await tester.pump();
    }

    Future<void> tapCandy(WidgetTester tester) async {
      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();
    }

    Iterable<SendLuckyGiftEvent> flushes() =>
        banner.seen.whereType<SendLuckyGiftEvent>();

    bool sessionEnded() => banner.seen.any((e) => e is EndBannerEvent);

    testWidgets('the tap animates immediately and charges nothing yet',
        (tester) async {
      await pumpCandy(tester);

      await tapCandy(tester);

      expect(animation.seen, hasLength(1),
          reason: 'the sender sees their own candy in the same frame');
      expect(flushes(), isEmpty,
          reason: 'the network flush is batched, the animation is not');
      expect(LuckyGiftController.instance.numOfRequest, 1);

      await tester.pump(GiftCombo.luckySessionTimeout + oneFrame);
    });

    testWidgets('the candy flies to the seat the PLACE names', (tester) async {
      await pumpCandy(tester, seatNumber: 4);

      await tapCandy(tester);

      final event = animation.seen.single as LuckyGiftAnaimationManagerEvent;
      expect(event.ids, ['42']);
      // The transport answers 1-based; the resolver wants the 0-based grid
      // index. Asking the place is what replaced the audio screen's mirror,
      // which is empty in a live and stale the moment a mic changes hands.
      expect(event.index, [3]);

      await tester.pump(GiftCombo.luckySessionTimeout + oneFrame);
    });

    testWidgets('a place with no numbered seats flies to "no seat", not seat 0',
        (tester) async {
      await pumpCandy(tester, seatNumber: null);

      await tapCandy(tester);

      final event = animation.seen.single as LuckyGiftAnaimationManagerEvent;
      expect(event.index, [-1],
          reason: '-1 is what the resolver already means by "no seat"; 0 is '
              'the first mic');

      await tester.pump(GiftCombo.luckySessionTimeout + oneFrame);
    });

    testWidgets('the first flush leaves while the session is still open',
        (tester) async {
      await pumpCandy(tester);
      await tapCandy(tester);

      await tester.pump(GiftCombo.luckyFlushInterval + oneFrame);

      expect(flushes(), hasLength(1),
          reason: 'sending does not wait for the session to end');
      expect(sessionEnded(), isFalse,
          reason: 'the sender may still keep tapping');
      expect(LuckyGiftController.instance.numOfRequest, 0,
          reason: 'the flushed taps are consumed, never re-sent');

      await tester.pump(GiftCombo.luckySessionTimeout + oneFrame);
    });

    testWidgets('one session keeps flushing while the sender keeps tapping',
        (tester) async {
      await pumpCandy(tester);

      await tapCandy(tester);
      await tester.pump(GiftCombo.luckyFlushInterval + oneFrame);
      await tapCandy(tester);
      await tester.pump(GiftCombo.luckyFlushInterval + oneFrame);

      expect(flushes(), hasLength(2));
      expect(sessionEnded(), isFalse);

      await tester.pump(GiftCombo.luckySessionTimeout + oneFrame);
    });

    testWidgets('a tap inside the window extends the session', (tester) async {
      await pumpCandy(tester);
      await tapCandy(tester);

      await tester.pump(GiftCombo.luckySessionTimeout - oneFrame);
      expect(sessionEnded(), isFalse);

      await tapCandy(tester);
      await tester.pump(GiftCombo.luckySessionTimeout - oneFrame);
      expect(sessionEnded(), isFalse,
          reason: 'the window restarts from the LAST tap');

      await tester.pump(oneFrame * 2);
      expect(sessionEnded(), isTrue);
    });

    testWidgets('the session ends when the window runs out', (tester) async {
      await pumpCandy(tester);
      await tapCandy(tester);

      await tester.pump(GiftCombo.luckySessionTimeout - oneFrame);
      expect(sessionEnded(), isFalse);

      await tester.pump(oneFrame * 2);
      expect(sessionEnded(), isTrue);
      expect(GiftCombo.active.value, TypeCandy.non,
          reason: 'the gift box comes back');
    });

    testWidgets('the window is longer than the flush, so a run really runs',
        (tester) async {
      // The regression that made this file worth writing: cutting the session
      // to the flush interval closes the panel in the tapper's face.
      await pumpCandy(tester);
      await tapCandy(tester);

      await tester.pump(GiftCombo.luckyFlushInterval + oneFrame);
      expect(flushes(), hasLength(1));
      expect(sessionEnded(), isFalse,
          reason: 'a flush must never be mistaken for the end of the run');

      await tester.pump(GiftCombo.luckySessionTimeout + oneFrame);
      expect(sessionEnded(), isTrue);
    });
  });

  // ===========================================================================
  group('server-set durations reach the actual timers, not just a field', () {
    // GiftCombo carries process-global state, so every test here restores it -
    // otherwise a value picked to prove a point here would leak into every
    // other test in this file (and the ones above, which read
    // GiftCombo.normalSendDelay/luckySessionTimeout back rather than
    // hardcoding 1s/3s, so they would silently keep passing against the wrong
    // number instead of catching the leak).
    setUp(() {
      GiftCombo.applyFromJson(
          {'normal_delay_ms': 1000, 'lucky_session_ms': 3000});
    });
    tearDown(() {
      GiftCombo.applyFromJson(
          {'normal_delay_ms': 1000, 'lucky_session_ms': 3000});
    });

    Future<List<int?>> pumpNormalCandy(WidgetTester tester) async {
      final sent = <int?>[];
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: NormalCandy(
                onStart: (_) {}, onFlush: (b) => sent.add(b.units), picked: () => 1, accept: (_, __) => true,
                closesSheetAfterCombo: false,
                gradientColors: const [Color(0xFFFFD700)],
              ),
            ),
          ),
        ),
      );
      // An explicit (even zero) duration is what makes fake-async actually
      // process due timers - a bare pump() only flushes microtasks, which
      // would leave a Timer(Duration.zero) (the zero-delay case) pending.
      await tester.pump(Duration.zero);
      return sent;
    }

    testWidgets(
        'a server normal_delay_ms of 2500 makes the batch wait 2500ms, not 1s',
        (tester) async {
      const serverDelay = Duration(milliseconds: 2500);
      const oldDefault = Duration(seconds: 1);
      // This is the exact shape VersionController/EnterRoomCollection send:
      // {gift_combo: {normal_delay_ms, lucky_session_ms}}.
      GiftCombo.applyFromJson(
          {'normal_delay_ms': serverDelay.inMilliseconds, 'lucky_session_ms': 3000});

      final sent = await pumpNormalCandy(tester);

      await tester.pump(oldDefault + oneFrame);
      expect(sent, isEmpty,
          reason: 'the old 1s default is long gone; a timer still tied to '
              'the constant would have fired by now');

      await tester.pump(serverDelay - oldDefault);
      expect(sent, [1], reason: 'the server value (2500ms) is what actually ran');
    });

    testWidgets('a server normal_delay_ms of 0 sends on the tap, with no ring',
        (tester) async {
      GiftCombo.applyFromJson(
          {'normal_delay_ms': 0, 'lucky_session_ms': 3000});

      final sent = await pumpNormalCandy(tester);

      // No extra pump/advance beyond the one inside pumpNormalCandy: zero
      // delay means the send already happened, not "happens very soon".
      expect(sent, [1]);
      expect(find.byType(CircularPercentIndicator), findsNothing,
          reason: 'nothing to drain over a zero-length window');
    });

    testWidgets(
        'a server lucky_session_ms of 4500 keeps the panel open 4500ms, not 3s',
        (tester) async {
      const serverSession = Duration(milliseconds: 4500);
      const oldDefault = Duration(seconds: 3);
      GiftCombo.applyFromJson({
        'normal_delay_ms': 1000,
        'lucky_session_ms': serverSession.inMilliseconds,
      });

      di.registerSingleton<LuckyGiftBannerBloc>(_RecordingBannerBloc());
      di.registerSingleton<LuckyGiftAnaimationManagerBloc>(
          _RecordingAnimationBloc());
      di.registerSingleton<GiftBloc>(GiftBloc());
      di<GiftBloc>().add(const ChangeGiftDataEvent(
          giftId: 77, numOfGift: 1, giftPrice: 5, categoryId: 1));
      RoomData.instance.room = EnterRoomModel(id: 998);
      GiftUserOnly.userSelected = '42';
      GiftBottomBar.numberOfGift.value = 1;
      LuckyGiftController.instance.numOfRequest = 0;
      GiftCombo.active.value = TypeCandy.luckyCandy;
      addTearDown(() async {
        GiftUserOnly.userSelected = '';
        LuckyGiftController.instance.numOfRequest = 0;
        GiftCombo.active.value = TypeCandy.non;
        await di.reset();
      });
      final banner = di<LuckyGiftBannerBloc>() as _RecordingBannerBloc;
      bool sessionEnded() => banner.seen.any((e) => e is EndBannerEvent);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: LuckyCandy(
                transport: _SeatStub(4),
                showData: true,
                gradientColors: const [Color(0xFFFFD700)],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();

      await tester.pump(oldDefault + oneFrame);
      expect(sessionEnded(), isFalse,
          reason: 'the old 3s default is long gone; a timer still tied to '
              'the constant would have closed the panel by now');

      await tester.pump(serverSession - oldDefault);
      expect(sessionEnded(), isTrue,
          reason: 'the server value (4500ms) is what actually ran');
    });

    test('a missing gift_combo field keeps the durations already in effect',
        () {
      GiftCombo.applyFromJson(
          {'normal_delay_ms': 1234, 'lucky_session_ms': 5678});

      GiftCombo.applyFromJson(null);
      expect(GiftCombo.normalSendDelay, const Duration(milliseconds: 1234));
      expect(GiftCombo.luckySessionTimeout, const Duration(milliseconds: 5678));

      GiftCombo.applyFromJson(<String, dynamic>{});
      expect(GiftCombo.normalSendDelay, const Duration(milliseconds: 1234));
      expect(GiftCombo.luckySessionTimeout, const Duration(milliseconds: 5678));

      GiftCombo.applyFromJson('not a map');
      expect(GiftCombo.normalSendDelay, const Duration(milliseconds: 1234));
      expect(GiftCombo.luckySessionTimeout, const Duration(milliseconds: 5678));
    });

    test('a lucky_session_ms below the 1s floor is refused, never reaching zero',
        () {
      GiftCombo.applyFromJson(
          {'normal_delay_ms': 1000, 'lucky_session_ms': 2000});

      GiftCombo.applyFromJson({'lucky_session_ms': 0});
      expect(GiftCombo.luckySessionTimeout, const Duration(milliseconds: 2000),
          reason: 'zero would close the lucky panel on the very first tap');

      GiftCombo.applyFromJson({'lucky_session_ms': 500});
      expect(GiftCombo.luckySessionTimeout, const Duration(milliseconds: 2000),
          reason: 'below the backend floor of 1s is refused, not clamped up');
    });

    test('a negative normal_delay_ms is refused, never reaching the timer', () {
      GiftCombo.applyFromJson({'normal_delay_ms': 800});

      GiftCombo.applyFromJson({'normal_delay_ms': -50});
      expect(GiftCombo.normalSendDelay, const Duration(milliseconds: 800));
    });
  });

  // ===========================================================================
  test('the send delay and the session length are not the same duration', () {
    // They were made equal once, by being given the same name.
    expect(
      GiftCombo.luckySessionTimeout,
      greaterThan(GiftCombo.normalSendDelay),
      reason: 'a lucky run is meant to be tapped repeatedly; a normal combo is '
          'a wait the sender sits through',
    );
    expect(GiftCombo.luckyFlushInterval, lessThan(GiftCombo.luckySessionTimeout),
        reason: 'a session that ends on its own first flush is not a session');
  });
}

/// A place whose only interesting answer is the seat a candy flies to.
class _SeatStub implements GiftTransport {
  final int? seat;

  _SeatStub(this.seat);

  @override
  String get placeId => '4021';
  @override
  String get ownerId => '7';
  @override
  int? get luckyWinAnnounceThreshold => 2000;
  @override
  bool get supportsLuckyGifts => true;
  @override
  bool get hasFixedRecipient => false;
  @override
  Listenable get recipientsListenable => noRecipientUpdates;
  @override
  List<GiftRecipient> currentRecipients() => const [];
  @override
  int? seatOf(String userId) => seat;
  @override
  GiftSender? get customSend => send;
  ResultFuture<GiftSendReceipt> send(GiftSendRequest request) async =>
      const Right(GiftSendReceipt('ok'));
  @override
  bool get serverPublishesGiftFrame => true;
  @override
  void creditLocalSend(GiftSendRequest request) {}
}

/// Records what the candy asks for instead of running it: the real handlers go
/// to the network and to the seat-position resolver, and what is under test is
/// WHEN each request is made.
class _RecordingBannerBloc extends LuckyGiftBannerBloc {
  _RecordingBannerBloc()
      : super(sendLuckyGiftUc: SendLuckyGiftUC(_UnusedRoomRepo()));

  final List<BaseLuckyGiftBannerEvent> seen = [];

  @override
  void add(BaseLuckyGiftBannerEvent event) => seen.add(event);
}

class _RecordingAnimationBloc extends LuckyGiftAnaimationManagerBloc {
  final List<BaseLuckyGiftAnaimationManagerEvent> seen = [];

  @override
  void add(BaseLuckyGiftAnaimationManagerEvent event) => seen.add(event);
}

class _UnusedRoomRepo implements LuckyGiftRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('the network was reached: ${invocation.memberName}');
}
