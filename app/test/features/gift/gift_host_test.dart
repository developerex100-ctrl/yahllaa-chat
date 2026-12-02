import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/presentation/gift_host.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_gift_host.dart';

/// What the screen that hosts a gift session answers to the gifts: nothing at all where there is no host
/// (a moment, a reel), and plain closures where there is one.
void main() {
  setUp(Places.clear);
  tearDown(Places.clear);

  PlaceEntry host(Map<String, Object?> data) => PlaceEntry(id: 'host', data: data);

  group('no host: the gifts behave as in a moment or a reel', () {
    test('nothing is ending, no screen is the host screen, effects and banners are wanted', () {
      expect(GiftHost.ending, isFalse);
      expect(GiftHost.onHostScreen, isFalse);
      expect(GiftHost.showGiftEffects, isTrue);
      expect(GiftHost.showAnnouncements, isTrue);
    });

    test('opening a banner and the lucky host go nowhere and do not throw', () {
      GiftHost.openBanner({'a': 1});
      expect(LuckyHost.ending, isFalse);
      LuckyHost.broadcast({'a': 1});
      LuckyHost.sendChat('t', null);
      LuckyHost.openBanner({'a': 1});
    });
  });

  group('a host answers', () {
    test('each question from its own closure', () {
      Places.register('gift.host', host({
        'ending': () => true,
        'onHostScreen': () => true,
        'showGiftEffects': () => false,
        'showAnnouncements': () => false,
      }));
      expect(GiftHost.ending, isTrue);
      expect(GiftHost.onHostScreen, isTrue);
      expect(GiftHost.showGiftEffects, isFalse);
      expect(GiftHost.showAnnouncements, isFalse);
    });

    test('opening a banner reaches the host with the banner', () async {
      final seen = <Map<String, Object?>>[];
      Places.register('gift.open_banner', host({
        'call': (Map<String, Object?> args) async {
          seen.add(args);
          return <String, Object?>{};
        },
      }));
      GiftHost.openBanner({'id': 7});
      await Future<void>.delayed(Duration.zero);
      expect(seen.single['banner'], {'id': 7});
    });

    test('the lucky host: ending, broadcast, chat line and banner', () async {
      final frames = <Map<String, dynamic>>[];
      final lines = <(String, Map<String, dynamic>?)>[];
      final banners = <Object?>[];
      Places.register('lucky_gift.host', host({
        'ending': () => true,
        'broadcast': (Map<String, dynamic> f) => frames.add(f),
        'sendChat': (String t, Map<String, dynamic>? d) => lines.add((t, d)),
      }));
      Places.register('lucky_gift.open_banner', host({
        'call': (Map<String, Object?> args) async {
          banners.add(args['banner']);
          return <String, Object?>{};
        },
      }));
      expect(LuckyHost.ending, isTrue);
      LuckyHost.broadcast({'action': 'x'});
      LuckyHost.sendChat('lucky_gift_winner', {'w': 1});
      LuckyHost.openBanner({'b': 2});
      await Future<void>.delayed(Duration.zero);
      expect(frames.single, {'action': 'x'});
      expect(lines.single.$1, 'lucky_gift_winner');
      expect(lines.single.$2, {'w': 1});
      expect(banners.single, {'b': 2});
    });
  });
}
