import 'dart:io';

import 'package:general/src/core/base/places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/realtime/realtime_event_handlers.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/domain/gift_combo.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart' as gift_side;
import 'package:general/src/features/gift/gift_look.dart';
import 'package:general/src/features/gift/gift_module.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:get_it/get_it.dart';

void main() {
  final savedNormal = GiftCombo.normalSendDelay;
  final savedLucky = GiftCombo.luckySessionTimeout;

  setUp(() {
    Places.clear();
    PayloadKeys.clear();
    stripRenderers.clear();
    realtimeEventHandlers.clear();
    roomOverlays.clear();
    roomTools.clear();
    roomSessionListeners.clear();
  });
  tearDown(() {
    Places.clear();
    PayloadKeys.clear();
    stripRenderers.clear();
    GiftCombo.normalSendDelay = savedNormal;
    GiftCombo.luckySessionTimeout = savedLucky;
  });

  test('installing the gift module fills the gift surface places', () {
    expect(Places.entries('gift.open'), isEmpty);
    GiftModule().registerDependencies(GetIt.asNewInstance());
    for (final key in ['gift.open', 'gift.refresh_bag', 'gift.host', 'gift.listen']) {
      expect(Places.entry(key, 'gift'), isNotNull, reason: key);
    }
  });

  test('installing the gift module registers its eight looks: the gift sheet classic, modern, mico, nuo, zujaji and snapy, the gift button classic and picture_icons', () {
    final kept = List.of(lookRegistry.all);
    addTearDown(() {
      lookRegistry.clear();
      kept.forEach(lookRegistry.register);
    });
    lookRegistry.clear();
    expect(lookRegistry.all, isEmpty);

    GiftModule().registerDependencies(GetIt.asNewInstance());

    expect(lookRegistry.all.map((r) => r.id).toSet(), {
      'gifts.sheet#classic',
      'gifts.sheet#modern',
      'gifts.sheet#mico',
      'gifts.sheet#nuo',
      'gifts.sheet#zujaji',
      'gifts.sheet#snapy',
      'gifts.button#classic',
      'gifts.button#picture_icons',
    });
  });

  test('installing the gift module gives the chat the card it draws a gift with and the send it pays one by', () {
    GiftModule().registerDependencies(GetIt.asNewInstance());

    expect(Places.entry('chat.message_renderers', 'gift'), isNotNull);
    expect(Places.entry('gift.send_at', 'gift'), isNotNull);
    expect(Places.read<String Function()>('gift.open', 'label')?.call(), isNotEmpty);
  });

  test('installing the gift module makes gift_combo from a server answer apply', () {
    GiftModule().registerDependencies(GetIt.asNewInstance());
    expect(PayloadKeys.isListened('gift_combo'), isTrue);
    PayloadKeys.deliver({
      'gift_combo': {'normal_delay_ms': 1234, 'lucky_session_ms': 4321}
    });
    expect(GiftCombo.normalSendDelay, const Duration(milliseconds: 1234));
    expect(GiftCombo.luckySessionTimeout, const Duration(milliseconds: 4321));
  });

  test('the gift contract lives in the gift feature, the base keeps no copy', () {
    expect(gift_side.noRecipientUpdates, isNotNull);
    for (final f in ['gift_contract', 'gift_recipient', 'gift_surface', 'gift_chat_line']) {
      expect(File('lib/src/core/base/$f.dart').existsSync(), isFalse, reason: f);
    }
  });

  test('installing the gift module registers its shell banner, and again without a clash', () {
    GiftModule().registerDependencies(GetIt.asNewInstance());
    GiftModule().registerDependencies(GetIt.asNewInstance());
    final byId = {for (final b in stripRenderers.all) b.id: b};
    expect(byId.keys, unorderedEquals(['gift_normal']));
    expect(byId['gift_normal']!.order, 10);
    expect(byId['gift_normal']!.gated, isFalse);
    expect(byId['gift_normal']!.feature, 'gift');
  });

  test('the module fills the gift.session place: overlay and session hooks, once even when installed twice', () {
    Places.clearPlace('gift.session');
    GiftModule().registerDependencies(GetIt.asNewInstance());
    GiftModule().registerDependencies(GetIt.asNewInstance());
    // the lucky gifts add-on fills its own place (its module registers it)
    final entries = Places.entries('gift.session');
    expect(entries.map((e) => e.id), ['gift']);
    expect(entries.single.feature, 'gift');
    for (final key in ['overlay', 'total', 'totalStat', 'button', 'chatLine', 'frames', 'start', 'leave', 'closeScreen', 'minimize', 'tearDown']) {
      expect(entries.single.data[key], isNotNull, reason: key);
    }
  });

  group('gift realtime events', () {
    test('the banner event is registered by the module, twice without a clash', () {
      GiftModule().registerDependencies(GetIt.asNewInstance());
      GiftModule().registerDependencies(GetIt.asNewInstance());
      expect(realtimeEventHandlers.all.map((h) => h.id),
          unorderedEquals(['gift_banner']));
    });

    test('a gift_banner out of room reaches the banner queue as normal; the in-room copy is dropped', () {
      GiftModule().registerDependencies(GetIt.asNewInstance());
      if (!GetIt.instance.isRegistered<ShowBannersBloc>()) {
        GetIt.instance.registerSingleton<ShowBannersBloc>(ShowBannersBloc());
      }
      final queue = GiftController().userBannerData;
      queue.clear();
      addTearDown(queue.clear);
      final payload = {'gift': {'place_id': 5}, 'num_gift': 1};
      expect(dispatchRealtimeEvent('gift_banner', payload, inSession: true, currentSessionId: '5'), isFalse);
      expect(queue, isEmpty);
      expect(dispatchRealtimeEvent('gift_banner', payload, inSession: false), isTrue);
      expect(queue.single['bannerType'], 'normal');
    });
  });
}
