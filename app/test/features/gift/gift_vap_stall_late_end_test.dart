// A gift longer than the stall window is released by the queue (GiftQueueManager.onHeadStalled -> GiftPlaybackAdvancer). Releasing a vap head
// tears its widget down, and vap 2.0.21 ends every stopPlay with onVideoComplete, so the released clip reports "ended" a moment later. That late
// end belongs to the gift already released: it must not drop the gift that now plays.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/queue/gift_playback_advancer.dart';

Map<String, dynamic> _gift(String id, String path) => {
      'uniqueId': id,
      'pathGift': path,
      'giftType': 'vap',
      'isFamousGift': false,
      'wappel': const {'wappelImage': ''},
    };

List<String> _ids() => [for (final g in GiftController().normalGiftsToShow.toList()) '${g['uniqueId']}'];

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 150));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var now = DateTime(2026, 11, 23, 12);

  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('gift_vap_late_end').path);
  });

  setUp(() {
    if (!di.isRegistered<GiftBloc>()) di.registerLazySingleton(() => GiftBloc());
    if (!di.isRegistered<AlphaGiftManagerBloc>()) di.registerLazySingleton(() => AlphaGiftManagerBloc());
    now = DateTime(2026, 11, 23, 12);
    GiftPlaybackAdvancer.clock = () => now;
    GiftPlaybackAdvancer.forgetReleasedClips();
    GiftController().normalGiftsToShow
      ..clear()
      ..add(_gift('a', 'a.mp4'))
      ..add(_gift('b', 'b.mp4'));
  });

  tearDown(() {
    GiftController().normalGiftsToShow.clear();
    GiftPlaybackAdvancer.clock = DateTime.now;
    GiftPlaybackAdvancer.forgetReleasedClips();
  });

  GiftPlaybackAdvancer advancer() => const GiftPlaybackAdvancer();
  String clipOf(String path) => EndPoints.getImage(path);

  test('the late end of the released gift is ignored: the next gift stays', () async {
    final head = GiftController().normalGiftsToShow.first;
    advancer().onHeadStalled(head);
    await _settle();
    expect(_ids(), ['b'], reason: 'the stall release dropped gift a and played b');

    now = now.add(const Duration(milliseconds: 50));
    advancer().onVapCompleted(clip: clipOf('a.mp4'));
    await _settle();

    expect(_ids(), ['b'], reason: 'the late end of a is not the end of b');
  });

  test('the end of the gift that now plays still advances the queue', () async {
    advancer().onHeadStalled(GiftController().normalGiftsToShow.first);
    await _settle();
    advancer().onVapCompleted(clip: clipOf('a.mp4'));
    await _settle();

    advancer().onVapCompleted(clip: clipOf('b.mp4'));
    await _settle();

    expect(_ids(), isEmpty, reason: 'b really ended');
  });

  test('a note of a release is used once and expires: a later end of the same clip is a real end', () async {
    advancer().onHeadStalled(GiftController().normalGiftsToShow.first);
    await _settle();
    now = now.add(GiftPlaybackAdvancer.lateEndWindow + const Duration(milliseconds: 1));

    advancer().onVapCompleted(clip: clipOf('a.mp4'));
    await _settle();

    expect(_ids(), isEmpty, reason: 'nothing was owed by then, so the end counts');
  });

  test('the note of a release is spent by the first late end: the next gift with the same clip really ends once', () async {
    GiftController().normalGiftsToShow
      ..clear()
      ..add(_gift('a', 'u.mp4'))
      ..add(_gift('b', 'u.mp4'));
    advancer().onHeadStalled(GiftController().normalGiftsToShow.first);
    await _settle();
    expect(_ids(), ['b']);

    now = now.add(const Duration(milliseconds: 50));
    advancer().onVapCompleted(clip: clipOf('u.mp4'));
    await _settle();
    expect(_ids(), ['b'], reason: 'the late end of a is ignored');

    now = now.add(const Duration(milliseconds: 50));
    advancer().onVapCompleted(clip: clipOf('u.mp4'));
    await _settle();
    expect(_ids(), isEmpty, reason: 'the end of b, with the same clip, moves the queue');
  });

  test('an end with no clip named (an older player) behaves as before', () async {
    advancer().onVapCompleted();
    await _settle();
    expect(_ids(), ['b']);
  });
}
