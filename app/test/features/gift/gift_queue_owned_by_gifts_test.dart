import 'package:general/src/features/gift/gift_types.dart';
// The gift queue is advanced by gift clips, and by nothing else.
//
// The four cache players in `core/widgets/cache` sit at the end of every
// download-and-decode path in the app, so they report a clip's ending to
// `ClipOutcomeSignal`. Which clips are entitled to do that was never checked:
// `CacheAlphaWidget` and `CachedVapWidget` reported on every instance, and
// `CacheSvgaWidget` checked its flag on the success path but not on the
// failure path. A room emoji, a rank medal, a seat frame or a VIP card that
// finished — or merely failed to download — therefore removed the paid-for
// gift sitting at the head of the queue.
//
// AND THE FLAG ITSELF WAS TWO QUESTIONS. `isShowGift` decided both HOW the
// clip plays (one pass, not a loop) and WHO owns the gift queue, so everything
// that merely wanted to play once had to claim the queue to get it: the
// super-boom explosion, the mall-bag preview, and — through
// `ImageViewWidget(oneShot: true)` — the flying lucky-gift candy, once per seat,
// and the asri / zujaji room-card level badge. They are now two
// parameters, `playOnce` and `ownsGiftQueue`, and only `features/gift`'s own
// overlay passes the second.
//
// REVERSAL. Run this file on cdf932d10 (the commit before the guard) and the
// three "not a gift" tests FAIL: the queue is 1 where it should be 2, because
// the unrelated clip dropped the gift. Run the `two questions` group on
// c8578fbb6 (the guard, before the split) with `playOnce:` read as
// `isShowGift:` and its "not a gift" cases FAIL the same way, while its
// "is a gift" case passes on both trees — the other half of the proof, that
// neither change closed the real gift path along with the impostors.
//
// The failure path is the one driven here because it is the only one that can
// be reached offline and deterministically: a missing asset resolves to null
// inside SvgaMovieCache and an empty url short-circuits in CachedVapWidget's
// initState, so no plugin, socket or platform view is involved.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/animated_media/animation_player_module.dart';
import 'package:general/src/core/base/animated_asset_renderers.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/animated_media/clip_outcome_signal.dart';
import 'package:general/src/features/animated_media/widgets/cache_vap_widget.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/queue/gift_playback_advancer.dart';
import 'package:general/src/features/gift/presentation/queue/gift_queue_manager.dart';
import 'package:general/src/features/animated_media/widgets/cache_svga_widget.dart';

/// An svga path that is guaranteed not to be in the bundle, so
/// `SvgaMovieCache.loadFromAsset` returns null and the widget takes its
/// load-failure branch without touching the network.
///
/// One path per case, because the cache keys its in-flight loads by path and a
/// load still unresolved when a test ends is handed to the next test that asks
/// for the same path — which is enough for one case to decide another's
/// outcome. (Measured: the owner case below reported nothing when it shared a
/// path with the two cases before it, and reported correctly the moment it had
/// its own.)
const _missingSvga = 'assets/svga/__does_not_exist__.svga';
const _missingSvgaBoom = 'assets/svga/__does_not_exist_boom__.svga';
const _missingSvgaCandy = 'assets/svga/__does_not_exist_candy__.svga';
const _missingSvgaBadge = 'assets/svga/__does_not_exist_badge__.svga';
const _missingSvgaOwner = 'assets/svga/__does_not_exist_owner__.svga';
const _missingSvgaStall = 'assets/svga/__does_not_exist_stall__.svga';

/// Records what core reported, for the tests that assert on the signal itself
/// rather than on the queue it drives.
class _RecordingHandler implements ClipOutcomeHandler {
  final List<String> calls = [];

  @override
  void onAlphaLoadFailed({required bool Function() isStale}) =>
      calls.add('alphaLoadFailed');
  @override
  void onAlphaCompleted({required bool Function() isStale}) =>
      calls.add('alphaCompleted');
  @override
  void onSvgaFinished() => calls.add('svgaFinished');
  @override
  void onVapLoadFailed() => calls.add('vapLoadFailed');
  @override
  void onVapCompleted({String? clip}) => calls.add('vapCompleted');
  @override
  void onVideoFileMissing() => calls.add('videoFileMissing');
  @override
  void onVideoLoadFailed() => calls.add('videoLoadFailed');
  @override
  void onVideoEnded() => calls.add('videoEnded');
}

Widget _host(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: child),
    );

/// Two gifts waiting to play, added through the same legacy list facade the
/// cache players mutate. `add` does not emit a bloc event, so the queue starts
/// in a known state with nothing on screen.
void _seedTwoGifts() {
  final queue = GiftController().normalGiftsToShow;
  queue.clear();
  for (var i = 1; i <= 2; i++) {
    queue.add({
      'uniqueId': 'seeded_gift_$i',
      'pathGift': 'gift_$i.svga',
      'giftType': 'svga',
      'isFamousGift': false,
      'wappel': const {'wappelImage': ''},
    });
  }
}

/// Reads the queue length and then empties it.
///
/// `clear()` is what cancels GiftQueueManager's periodic cleanup timer, which
/// `add` armed. It has to happen inside the test body: flutter_test checks for
/// pending timers when the body returns, before tearDown runs.
int _drainAndCount() {
  final length = GiftController().normalGiftsToShow.length;
  GiftController().normalGiftsToShow.clear();
  return length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('gift_queue_guard');
    Hive.init(tempDir.path);
  });

  setUp(() {
    animatedAssetRenderers.clear();
    AnimationPlayerModule().registerDependencies(GetIt.asNewInstance());
    if (!di.isRegistered<GiftBloc>()) {
      di.registerLazySingleton(() => GiftBloc());
    }
    if (!di.isRegistered<AlphaGiftManagerBloc>()) {
      di.registerLazySingleton(() => AlphaGiftManagerBloc());
    }
    // The real advancer, not a stand-in: the point of the test is what happens
    // to the real queue when core reports an ending.
    ClipOutcomeSignal.handler = const GiftPlaybackAdvancer();
  });

  tearDown(() {
    animatedAssetRenderers.clear();
    GiftController().normalGiftsToShow.clear();
    ClipOutcomeSignal.handler = null;
    GiftQueueManager().onHeadStalled = null;
  });

  group('a clip that is not a gift leaves the queue alone', () {
    testWidgets('svga: a medal / frame / emoji that fails to download',
        (tester) async {
      _seedTwoGifts();

      await tester.pumpWidget(
        _host(const CacheSvgaWidget(url: _missingSvga, isAsset: true)),
      );
      await tester.pump(const Duration(seconds: 2));

      expect(
        _drainAndCount(),
        2,
        reason: 'a non-gift svga failing to load must not drop a paid gift',
      );
    });

    testWidgets('vap: a room emoji with no playable url', (tester) async {
      _seedTwoGifts();

      await tester.pumpWidget(_host(const CachedVapWidget(url: '')));
      // Past the advancer's 3 s drop and 4 s next-gift timers.
      await tester.pump(const Duration(seconds: 6));

      expect(
        _drainAndCount(),
        2,
        reason: 'a non-gift vap failing to load must not drop a paid gift',
      );
    });

    testWidgets('vap: nothing is reported to core at all', (tester) async {
      final recorder = _RecordingHandler();
      ClipOutcomeSignal.handler = recorder;

      await tester.pumpWidget(_host(const CachedVapWidget(url: '')));
      await tester.pump(const Duration(seconds: 1));

      expect(recorder.calls, isEmpty);
    });
  });

  group('a real gift clip still advances the queue', () {
    testWidgets('svga: the gift overlay\'s clip fails to download',
        (tester) async {
      _seedTwoGifts();

      await tester.pumpWidget(
        _host(const CacheSvgaWidget(
          url: _missingSvga,
          isAsset: true,
          playOnce: true,
          ownsGiftQueue: true,
        )),
      );
      // Past _showNextAfterSvga's 650 ms hand-off.
      await tester.pump(const Duration(seconds: 2));

      expect(
        _drainAndCount(),
        1,
        reason: 'a gift that cannot play must release the queue behind it',
      );
    });

    testWidgets('vap: the gift overlay\'s clip has no playable url',
        (tester) async {
      _seedTwoGifts();

      await tester.pumpWidget(
        _host(const CachedVapWidget(url: '', ownsGiftQueue: true)),
      );
      await tester.pump(const Duration(seconds: 6));

      expect(
        _drainAndCount(),
        1,
        reason: 'a gift that cannot play must release the queue behind it',
      );
    });

    testWidgets('vap: the ending is reported to core', (tester) async {
      final recorder = _RecordingHandler();
      ClipOutcomeSignal.handler = recorder;

      await tester.pumpWidget(
        _host(const CachedVapWidget(url: '', ownsGiftQueue: true)),
      );
      await tester.pump(const Duration(seconds: 1));

      expect(recorder.calls, ['vapLoadFailed']);
    });
  });

  // Everything that only wanted to play once used to have to claim the queue
  // to get it. These are the four places that did, driven through the exact
  // widget each of them mounts.
  group('playing once and owning the queue are two questions', () {
    testWidgets('the super-boom explosion plays once and drops no gift',
        (tester) async {
      final recorder = _RecordingHandler();
      ClipOutcomeSignal.handler = recorder;
      _seedTwoGifts();

      // The `case 'svga'` arm of _SuperBoomVideoOverlay, verbatim.
      await tester.pumpWidget(
        _host(const CacheSvgaWidget(
          url: _missingSvgaBoom,
          isAsset: true,
          playOnce: true,
        )),
      );
      await tester.pump(const Duration(seconds: 2));

      expect(recorder.calls, isEmpty,
          reason: 'a one-shot explosion is not a gift clip');
      expect(_drainAndCount(), 2);
    });

    testWidgets('the flying lucky candy, once per seat, drops nothing',
        (tester) async {
      final recorder = _RecordingHandler();
      ClipOutcomeSignal.handler = recorder;
      _seedTwoGifts();

      // LuckyGiftSeatAnimation draws the gift ICON once for the bounce and
      // once PER TARGETED SEAT (`numberOfCircles` == seatPosition.length), so
      // one win was worth numberOfCircles + 1 advances. Nine mics is the
      // widest room the product ships: ten drawings, ten pops, for a single
      // paid-for win — and the win is money, so the gifts it dropped were too.
      await tester.pumpWidget(
        _host(Column(
          children: List.generate(
            10,
            (_) => const SizedBox(
              height: 8,
              child: CacheSvgaWidget(
                url: _missingSvgaCandy,
                isAsset: true,
                playOnce: true,
              ),
            ),
          ),
        )),
      );
      await tester.pump(const Duration(seconds: 2));

      expect(recorder.calls, isEmpty,
          reason: 'a gift ICON is drawn, not played');
      expect(_drainAndCount(), 2,
          reason: 'one win must never be worth ten pops of the queue');
    });

    testWidgets('a gift ICON drawn through ImageViewWidget claims nothing',
        (tester) async {
      // The bridge itself, which is where the two questions were confused:
      // `oneShot` is a DRAWING flag on all three of ImageViewWidget's branches,
      // and only the `.svga` one turned it into a queue claim. Every one of the
      // four impostors reaches the player through here — the lucky candy above,
      // and the asri / zujaji room-card level badges, whose own comment
      // already said the flag was for drawing.
      //
      // Asserted on the widget the bridge BUILDS rather than on a playback
      // outcome, because that is the part that is deterministic offline: the
      // bridge does not pass `isAsset`, so its svga would go to the network and
      // report nothing either way. A test that pumps it and finds the queue
      // untouched proves nothing at all.
      await tester.pumpWidget(
        _host(const ImageViewWidget(url: _missingSvgaBadge, oneShot: true)),
      );

      final drawn = tester.widget<CacheSvgaWidget>(
        find.byType(CacheSvgaWidget),
      );

      expect(drawn.playOnce, isTrue,
          reason: 'a gift icon is drawn in a single pass, not looped');
      expect(drawn.ownsGiftQueue, isFalse,
          reason: 'and drawing one must never make it the owner of the gift '
              'queue: nothing routed through ImageViewWidget is ever that');
    });

    testWidgets('the gift overlay still owns the queue', (tester) async {
      final recorder = _RecordingHandler();
      ClipOutcomeSignal.handler = recorder;

      // GiftDisplayStack's svga arm: the one clip that is both.
      await tester.pumpWidget(
        _host(const CacheSvgaWidget(
          url: _missingSvgaOwner,
          isAsset: true,
          playOnce: true,
          ownsGiftQueue: true,
        )),
      );
      await tester.pump(const Duration(seconds: 2));

      expect(recorder.calls, ['svgaFinished'],
          reason: 'splitting the flag must not silence the real owner');
    });
  });

  // Removing a claim is only safe because nothing depended on it being there:
  // the stall watchdog releases a head on head IDENTITY, whoever was supposed
  // to report. These two cases are the ones the removed claims used to cover.
  group('the head watchdog still covers every claim that was removed', () {
    testWidgets('a gift whose only would-be reporter was a non-gift clip',
        (tester) async {
      GiftQueueManager().onHeadStalled =
          const GiftPlaybackAdvancer().onHeadStalled;
      _seedTwoGifts();

      // The exact shape of the old accidental pump: a super-boom explosion
      // playing out beside a gift whose own player never reports. It used to
      // release the head; now nothing does but the watchdog.
      await tester.pumpWidget(
        _host(const CacheSvgaWidget(
          url: _missingSvgaStall,
          isAsset: true,
          playOnce: true,
        )),
      );
      di<GiftBloc>().add(const ShowGiftsEvent(
        pathGift: '',
        isShowGift: false,
        giftType: ShowGiftType.svga,
      ));

      await tester.pump(const Duration(seconds: 22));

      expect(di<GiftBloc>().state.gift, 'gift_2.svga',
          reason: 'the queue must not stall just because the clip that used '
              'to pump it by accident is no longer allowed to');
      expect(_drainAndCount(), 1);
    });

    testWidgets('the watchdog is armed by the queue, not by any player',
        (tester) async {
      GiftQueueManager().onHeadStalled =
          const GiftPlaybackAdvancer().onHeadStalled;
      _seedTwoGifts();

      // Nothing on screen at all. The 5 s cleanup timer is armed by `add`, so
      // a queue with no player anywhere still gets its head released.
      await tester.pumpWidget(_host(const SizedBox()));
      await tester.pump(const Duration(seconds: 22));

      expect(_drainAndCount(), 1);
    });
  });

  // Closing the guard above closes the accidental pump with it: an unrelated
  // emoji finishing was, in practice, what released a gift whose own player
  // never reported back. This is the deliberate replacement.
  group('a gift nobody reports on releases itself', () {
    testWidgets('the stalled head is dropped AND the next gift is played',
        (tester) async {
      GiftQueueManager().onHeadStalled =
          const GiftPlaybackAdvancer().onHeadStalled;
      _seedTwoGifts();

      // No player at all: this is the shape of a wedged native decoder, a
      // player unmounted during the advancer's wait, or a gift emitted while
      // the overlay is not in the tree.
      await tester.pumpWidget(_host(const SizedBox()));

      // Clear the bloc first, so 'gift_2 is playing' at the end can only have
      // come from this test's watchdog and not from an earlier one.
      di<GiftBloc>().add(const ShowGiftsEvent(
        pathGift: '',
        isShowGift: false,
        giftType: ShowGiftType.svga,
      ));

      // Nothing may move on the first passes — a gift that is simply long must
      // still get to play.
      await tester.pump(const Duration(seconds: 12));
      expect(GiftController().normalGiftsToShow.length, 2,
          reason: 'the watchdog must not cut a gift short');
      expect(di<GiftBloc>().state.gift, '');

      // Past the third cleanup pass, plus the advancer's 650 ms hand-off.
      await tester.pump(const Duration(seconds: 10));

      expect(di<GiftBloc>().state.gift, 'gift_2.svga',
          reason: 'dropping the head is only half the job: pruning without '
              'emitting is what left the queue full and the screen empty');
      expect(di<GiftBloc>().state.isShowGift, isTrue);
      expect(_drainAndCount(), 1);
    });

    testWidgets('a queue that is being reported on is never touched',
        (tester) async {
      GiftQueueManager().onHeadStalled =
          const GiftPlaybackAdvancer().onHeadStalled;
      _seedTwoGifts();
      await tester.pumpWidget(_host(const SizedBox()));

      // A real player reporting an ending resets the counter, so the watchdog
      // never fires on a healthy queue.
      await tester.pump(const Duration(seconds: 10));
      ClipOutcomeSignal.handler!.onSvgaFinished();
      await tester.pump(const Duration(seconds: 15));

      expect(_drainAndCount(), 1,
          reason: 'exactly one gift consumed — by the player, not the watchdog');
    });
  });
}
