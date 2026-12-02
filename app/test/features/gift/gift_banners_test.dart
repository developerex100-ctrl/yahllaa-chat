import 'package:general/src/core/base/app_window.dart';
import 'package:general/src/core/base/slots.dart' show StripItem;
import 'package:general/src/core/base/places.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_runtime.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/multi_tap_card.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_event.dart';
import 'package:general/src/features/gift/gift_module.dart' show giftNormalBannerSlot;
import 'package:general/src/features/gift/presentation/gift_banners.dart';
import 'package:general/src/features/gift/presentation/view/component/gift_banners/gift_banner_widget.dart'
    show GiftBannerSource, GiftBannerWidgetNew;
import 'package:general/src/features/room/room.dart';
import 'package:get_it/get_it.dart';

/// The gift banners the shell draws: which bank of data makes which banner, and
/// that a tap hands the banner's own data to "open the room it came from".
void main() {
  late ShowBannersBloc bloc;
  late List<Map<String, dynamic>> opened;

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('gift_banners').path));

  setUp(() {
    opened = [];
    AppWindow.floating.value = false;
  });
  tearDown(() async {
    GiftBannerWidgetNew.servedLoader = null;
    GiftBannerWidgetNew.carriedLoader = null;
    AppWindow.floating.value = false;
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester t, Widget Function(BuildContext) b) async {
    // Built here, not in setUp: a bloc made outside the test's fake-async zone
    // delivers its states on the real event loop, which pump() never runs.
    bloc = ShowBannersBloc();
    GetIt.instance.registerSingleton<ShowBannersBloc>(bloc);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) {
          ScreenUtil.init(c, designSize: const Size(390, 844));
          return Stack(children: [b(c)]);
        }),
      ),
    ));
  }

  Widget normal(BuildContext c) => GiftBanners.normal(c, opened.add);

  Future<void> emit(WidgetTester t, Map<String, dynamic> data) async {
    bloc.add(ShowBannerInAppEvent(bannerData: data));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
  }

  const normalData = {
    'bannerType': 'normal',
    'gift': {
      'num_gift': 1,
      's_image': 's',
      'r_image': 'r',
      'gift_img': '',
      '_seq': 1,
      'place_id': 5,
    },
  };

  testWidgets('the normal banner draws only for a normal banner and not in PiP', (t) async {
    await pump(t, normal);
    expect(find.byType(MultiTapCard), findsNothing);

    await emit(t, normalData);
    expect(find.byType(MultiTapCard), findsOneWidget);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));

    await emit(t, {'bannerType': 'lucky'});
    expect(find.byType(MultiTapCard), findsNothing);

    AppWindow.floating.value = true;
    await emit(t, normalData);
    expect(find.byType(MultiTapCard), findsNothing);
    // the banner widget loads its animation asynchronously; let it finish
    // while it is still mounted
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('tapping the normal banner opens the room of that banner', (t) async {
    await pump(t, normal);
    await emit(t, normalData);
    await t.tap(find.byType(MultiTapCard));
    await t.pump(const Duration(milliseconds: 600));
    expect(opened.length, 1);
    expect(opened.single['place_id'], 5);
    // the banner widget loads its animation asynchronously; let it finish
    // while it is still mounted
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('the registered slot opens the banner through the host', (t) async {
    Places.register('gift.open_banner', PlaceEntry(id: 'room', feature: 'voice_rooms', data: {
      'call': (Map<String, Object?> a) async {
        opened.add(Map<String, dynamic>.from(a['banner'] as Map));
        return <String, Object?>{};
      },
    }));
    addTearDown(() => Places.clearPlace('gift.open_banner'));

    await pump(t, (c) => giftNormalBannerSlot.builder(c, const StripItem(id: 't', kind: 'k'), () {}));
    await emit(t, normalData);
    await t.tap(find.byType(MultiTapCard));
    await t.pump(const Duration(milliseconds: 600));
    expect(opened.single['place_id'], 5);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  // ---- the strip the server chose (banner_img / banner_type of the banner payload) ----

  group('the strip the server chose', () {
    late List<String> served;
    late List<String> carried;

    void hook({bool servedThrows = false}) {
      served = [];
      carried = [];
      GiftBannerWidgetNew.servedLoader = (url) async {
        served.add(url);
        if (servedThrows) throw StateError('offline');
        return null;
      };
      GiftBannerWidgetNew.carriedLoader = (asset) async {
        carried.add(asset);
        return null;
      };
    }

    Map<String, dynamic> withBanner(Map<String, dynamic> extra) => {
          'bannerType': 'normal',
          'gift': {...(normalData['gift'] as Map<String, dynamic>), ...extra},
        };

    Future<void> show(WidgetTester t, Map<String, dynamic> data) async {
      await pump(t, normal);
      await emit(t, data);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    }

    test('only a non-empty SVGA strip is served, by any spelling of the type', () {
      expect(GiftBannerSource.servedUrl('files/b.svga', 'svga'), EndPoints.getImage('files/b.svga'));
      expect(GiftBannerSource.servedUrl('  files/b.svga ', ' SVGA '), EndPoints.getImage('files/b.svga'));
      expect(GiftBannerSource.servedUrl('', 'svga'), isNull);
      expect(GiftBannerSource.servedUrl('   ', 'svga'), isNull);
      expect(GiftBannerSource.servedUrl(null, 'svga'), isNull);
      expect(GiftBannerSource.servedUrl('files/b.mp4', 'mp4'), isNull, reason: 'this widget draws SVGA only');
      expect(GiftBannerSource.servedUrl('files/b.png', 'image'), isNull);
      expect(GiftBannerSource.servedUrl('files/b.svga', ''), isNull);
      expect(GiftBannerSource.servedUrl('files/b.svga', null), isNull);
      expect(GiftBannerSource.servedUrl(7, 'svga'), isNull);
    });

    testWidgets('a banner with a served SVGA strip asks for that strip', (t) async {
      hook();
      await show(t, withBanner({'banner_img': 'files/vip3.svga', 'banner_type': 'svga'}));
      expect(served, [EndPoints.getImage('files/vip3.svga')]);
    });

    testWidgets('a strip that cannot load draws the one the app carries', (t) async {
      hook();
      await show(t, withBanner({'banner_img': 'files/vip3.svga', 'banner_type': 'svga'}));
      expect(carried.length, 1, reason: 'the served strip came back empty: the carried one is the fallback');
    });

    testWidgets('a strip whose loading throws draws the one the app carries', (t) async {
      hook(servedThrows: true);
      await show(t, withBanner({'banner_img': 'files/vip3.svga', 'banner_type': 'svga'}));
      expect(served.length, 1);
      expect(carried.length, 1);
    });

    testWidgets('a banner with no served strip never asks for one (the payload of before)', (t) async {
      hook();
      await show(t, normalData);
      expect(served, isEmpty);
      expect(carried.length, 1);
    });

    testWidgets('a served strip of another type is not asked for', (t) async {
      hook();
      await show(t, withBanner({'banner_img': 'files/vip3.mp4', 'banner_type': 'mp4'}));
      expect(served, isEmpty);
      expect(carried.length, 1);
    });

    testWidgets('a banner with an empty strip field draws the carried strip', (t) async {
      hook();
      await show(t, withBanner({'banner_img': null, 'banner_type': null}));
      expect(served, isEmpty);
      expect(carried.length, 1);
    });
  });
}
