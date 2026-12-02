// app#148 review: every place that hands a product animation to the PAG player
// has a test that fails when its hook-up is removed, and an ordinary image
// still goes through its ordinary player.
import 'package:general/src/features/mall/test_mall_bag_param.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'package:general/src/features/mall/look_caches.dart';
import 'package:general/src/features/mall/look_catalogs.dart';
import 'dart:convert';
import 'package:general/src/features/mall/mall.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/cache/cache_image_widget.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/mall/presentation/controller/test_items_controller.dart';
import 'package:general/src/features/animated_media/pag/pag_feature.dart';
import 'package:general/src/features/animated_media/pag/pag_module.dart';
import 'package:general/src/features/animated_media/pag/pag_view.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/animated_media/widgets/cache_pag_widget.dart';

const _slot = Key('pag-slot');

class _NoopGiftBloc implements GiftBloc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}


void _installFakePlayer(List<String> seen) {
  PagPlayerHook.builder = ({
    required String url,
    double? width,
    double? height,
    required bool loop,
    Widget? fallback,
  }) {
    seen.add(url);
    return const SizedBox(key: _slot, width: 10, height: 10);
  };
}

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

Future<void> _pumpSome(WidgetTester tester) async {
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  late List<String> seen;

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('pw').path));

  setUp(() {
    EndPoints.setStorageBaseUrl('https://c/');
    seen = [];
    PagFeature.setEnabled(true);
    PagFeature.logger = (_) {};
    _installFakePlayer(seen);
  });
  tearDown(() {
    PagFeature.clearOverride();
    PagPlayerHook.builder = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_pag_plugin'), null);
  });

  group('ImageViewWidget keeps its ordinary players', () {
    for (final url in [
      'https://c/a.png',
      'https://c/a.jpg?v=2',
      'https://c/a.webp',
    ]) {
      testWidgets('$url is drawn by the image player, not PAG',
          (tester) async {
        await tester.pumpWidget(_host(ImageViewWidget(url: url, width: 40, height: 40)));
        await _pumpSome(tester);
        expect(find.byType(CacheImageWidget), findsOneWidget);
        expect(find.byKey(_slot), findsNothing);
        expect(seen, isEmpty);
      });
    }
  });

  group('the module', () {
    test('registerDependencies installs the player into the shared slot', () {
      PagPlayerHook.builder = null;
      PagModule().registerDependencies(GetIt.asNewInstance());
      expect(PagPlayerHook.builder, isNotNull);
    });

    test('it is part of the app composition', () {
      expect(appModules.whereType<PagModule>(), hasLength(1));
    });

    testWidgets('the installed player is the real PagView', (tester) async {
      PagPlayerHook.builder = null;
      PagModule().registerDependencies(GetIt.asNewInstance());
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_pag_plugin'),
              (call) async => <String, dynamic>{
                    'textureId': 1,
                    'width': 10.0,
                    'height': 10.0
                  });
      await tester.pumpWidget(_host(const CachePagWidget(url: 'https://c/w.pag')));
      expect(find.byType(PagView), findsOneWidget);
    });
  });

  group('entrance banner', () {
    testWidgets('a .pag wabble goes to the PAG player', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_pag_plugin'),
              (call) async => <String, dynamic>{
                    'textureId': 1,
                    'width': 10.0,
                    'height': 10.0
                  });
      await tester.pumpWidget(_host(const EntranceBannerView(
          url: 'https://c/w.pag', name: 'Sara', width: 300, height: 40)));
      expect(find.byType(PagView), findsOneWidget);
    });

    testWidgets('a .png wabble stays an image, no PAG player', (tester) async {
      await tester.pumpWidget(_host(const EntranceBannerView(
          url: 'https://c/w.png', name: 'Sara', width: 300, height: 40)));
      await _pumpSome(tester);
      expect(find.byType(PagView), findsNothing);
      expect(find.byType(ImageViewWidget), findsOneWidget);
    });
  });

  group('seat frame', () {
    Widget seat(String frame, String type) => _host(Center(
          child: SeatAvatarWidget(
            userId: '5',
            size: 100,
            attributes: {'fr': frame, 'frt': type, 'avatar': '', 'name': 'Sara'},
          ),
        ));

    testWidgets('a pag frame goes to the PAG player', (tester) async {
      await tester.pumpWidget(seat('https://c/f.pag', 'pag'));
      await _pumpSome(tester);
      expect(seen, ['https://c/f.pag']);
    });

    testWidgets('the declared pag type alone routes to PAG (no extension)',
        (tester) async {
      await tester.pumpWidget(seat('https://c/f', 'pag'));
      await _pumpSome(tester);
      expect(seen, ['https://c/f']);
    });

    testWidgets('a pag frame with no declared type is found by its extension',
        (tester) async {
      await tester.pumpWidget(seat('https://c/f.pag', ''));
      await _pumpSome(tester);
      expect(seen, ['https://c/f.pag']);
    });

    testWidgets('an ordinary image frame never reaches the PAG player',
        (tester) async {
      await tester.pumpWidget(seat('https://c/f.png', ''));
      await _pumpSome(tester);
      expect(seen, isEmpty);
    });
  });

  group('store / bag preview', () {
    Future<void> preview(WidgetTester tester, MallOrBagType tab, String url,
        String type) async {
      await tester.pumpWidget(_host(Builder(
        builder: (context) => TextButton(
          onPressed: () => TestItemsController.instance.onMallCardTap(
            context,
            TestMallBagParam(image: '', svg: url, type: type, name: 'x'),
            tab,
          ),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await _pumpSome(tester);
    }

    for (final tab in [MallOrBagType.frame]) {
      testWidgets('${tab.name}: a pag item goes to the PAG player',
          (tester) async {
        await preview(tester, tab, 'https://c/i.pag', 'pag');
        expect(seen, contains('https://c/i.pag'));
      });

      testWidgets('${tab.name}: the declared pag type alone routes to PAG',
          (tester) async {
        await preview(tester, tab, 'https://c/i', 'pag');
        expect(seen, contains('https://c/i'));
      });

      testWidgets('${tab.name}: a png item does not', (tester) async {
        await preview(tester, tab, 'https://c/i.png', 'png');
        expect(seen, isEmpty);
      });
    }
  });

  group('entering the room without a wabble', () {
    setUp(() {
      LookCatalogs.register();
      if (!di.isRegistered<GiftBloc>()) {
        di.registerSingleton<GiftBloc>(_NoopGiftBloc());
      }
    });
    tearDown(() => di.unregister<GiftBloc>());

    Future<void> storeWabbles() => HiveManager().saveData(
          LookCaches.wabblesBox,
          LookCaches.wabblesKey,
          jsonEncode([
            {'id': 0, 'img': 'https://c/default.png', 'image_type': 'png'},
            {'id': 9, 'img': 'https://c/nine.png', 'image_type': 'png'},
          ]),
        );

    Future<Map<String, dynamic>> enter(Object? wabbleId) async {
      await storeWabbles();
      final intro = <String, dynamic>{};
      await GiftController().userEntro({
        messageContent: {
          'wabbleId': wabbleId,
          userName: 'Sara',
          userImge: '',
        }
      }, intro);
      return intro;
    }

    test('no wabble (0, missing, unknown id) leaves the image empty',
        () async {
      for (final id in <Object?>[0, null, '0', 12345]) {
        final intro = await enter(id);
        expect(intro['wappelImage'], '', reason: 'wabbleId=$id');
      }
    });

    test('a worn wabble is passed on', () async {
      final intro = await enter(9);
      expect(intro['wappelImage'], 'https://c/nine.png');
    });
  });
}
