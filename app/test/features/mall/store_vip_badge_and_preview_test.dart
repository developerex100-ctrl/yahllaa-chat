// Owner 2026-11-16: a product that needs a VIP level says so on its card ("VIP n"), in every tab; the play button of a backdrop or a seat shape opens
// the preview of the scene with the item on it, with a purchase button, and the feature that draws the scene can replace the drawing.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'package:general/src/features/mall/look_preview.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_assets.dart';
import 'package:general/src/features/mall/presentation/component/store_look_preview.dart';
import 'package:general/src/features/mall/presentation/component/store_vip_badge.dart';
import 'package:general/src/features/mall/presentation/mall/bloc/mall_buy_bloc/mall_buy_bloc.dart';
import 'package:general/src/features/mall/store_kinds.dart';

import 'support/store_screens.dart';

/// A kind of the store that is a plain tab, as the room backgrounds (30) and the seat shapes (31) register theirs.
class _PlainKind extends StoreKind {
  const _PlainKind(this.wareType);

  @override
  final int wareType;

  @override
  String get label => 'k';

  @override
  String get emptyTitle => 'k';

  @override
  String get emptySub => '';
}

class _BuyBloc extends MallBuyBloc {
  _BuyBloc() : super(buyUseCase: BuyFromMallUseCase(mallBagBaseRepository: StoreFakes()));

  final events = <MallBuyEvent>[];

  @override
  void add(MallBuyEvent event) => events.add(event);
}

class _MallBloc extends MallBloc {
  _MallBloc() : super(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: StoreFakes()));

  final events = <MallEvent>[];

  @override
  void add(MallEvent event) => events.add(event);
}

void main() {
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('store_vip_badge').path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  setUp(() {
    StoreKinds.register(const _PlainKind(30));
    StoreKinds.register(const _PlainKind(31));
  });

  tearDown(() {
    Places.clear();
    StoreKinds.clearForTest();
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  MallModel ware({int? vip, String svg = '', String image = 'bg.png', bool owned = false}) => MallModel.fromJson({
        'id': 7,
        'name': 'Aurora',
        'title': 'Aurora',
        'price': 44,
        'image': image,
        'svg': svg,
        'image_type': '',
        if (owned) 'owned': true,
        if (vip != null) 'vip_level': vip,
      });

Finder playButton() => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == MallAssets.playCircle);
  Widget card(MallModel data, MallOrBagType tab, {int wareType = 5}) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 172, height: 215, child: MallProductItem(data: data, tabType: tab, wareType: wareType)),
            ),
          ),
        ),
      );

  group('the level the server sends', () {
    test('is read from vip_level; missing or unreadable is 0', () {
      expect(ware(vip: 1).vipLevel, 1);
      expect(ware(vip: 7).vipLevel, 7);
      expect(ware().vipLevel, 0);
      expect(MallModel.fromJson({'id': 1, 'image_type': '', 'vip_level': 'x'}).vipLevel, 0);
    });

    test('the badge says nothing for a product that needs no level', () {
      expect(storeVipBadgeText(0), isNull);
      expect(storeVipBadgeText(3), 'VIP 3');
    });
  });

  group('the badge on a card', () {
    for (final tab in MallOrBagType.values.where((t) => t != MallOrBagType.gift && t != MallOrBagType.extra && t != MallOrBagType.emoji && t != MallOrBagType.banner)) {
      testWidgets('shows "VIP 2" on a $tab card', (tester) async {
        phone(tester);
        await tester.pumpWidget(card(ware(vip: 2), tab));
        await tester.pump();
        expect(find.text('VIP 2'), findsOneWidget);
        expect(find.byType(StoreVipBadge), findsOneWidget);
      });
    }

    testWidgets('a product open to everyone has no badge', (tester) async {
      phone(tester);
      await tester.pumpWidget(card(ware(vip: 0), MallOrBagType.kind));
      await tester.pump();
      expect(find.byType(StoreVipBadge), findsNothing);
      expect(find.textContaining('VIP'), findsNothing);
    });

    testWidgets('the badge sits inside the card and moves nothing: the price, the name and the play button stay where they were', (tester) async {
      phone(tester);
      await tester.pumpWidget(card(ware(vip: 0), MallOrBagType.kind));
      await tester.pump();
      final plain = (
        price: tester.getTopLeft(find.text('44')),
        name: tester.getTopLeft(find.text('Aurora')),
        play: tester.getTopLeft(playButton()),
      );

      await tester.pumpWidget(card(ware(vip: 1), MallOrBagType.kind));
      await tester.pump();

      expect(tester.takeException(), isNull, reason: 'the badge makes the card overflow');
      final cardBox = tester.getRect(find.byType(MallProductItem));
      final badgeBox = tester.getRect(find.byType(StoreVipBadge));
      expect(cardBox.contains(badgeBox.topLeft) && cardBox.contains(badgeBox.bottomRight), isTrue);
      expect(tester.getTopLeft(find.text('44')), plain.price);
      expect(tester.getTopLeft(find.text('Aurora')), plain.name);
      expect(tester.getTopLeft(playButton()), plain.play);
    });
  });


  group('the play button of a kind card', () {
    testWidgets('a backdrop opens the preview: seats empty on the picture, a purchase button', (tester) async {
      phone(tester);
      await tester.pumpWidget(card(ware(vip: 1), MallOrBagType.kind, wareType: 30));
      await tester.pump();

      await tester.tap(playButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(StoreLookPreview), findsOneWidget);
      expect(find.text('Preview before buying'), findsOneWidget);
      expect(find.text('Purchase'), findsOneWidget);
      expect(find.text('VIP 1'), findsNWidgets(2), reason: 'the card behind and the preview each carry the badge');
      expect(find.text('Open seat'), findsNothing);
      for (var n = 1; n <= 8; n++) {
        expect(find.text('$n'), findsOneWidget, reason: 'seat $n on the empty scene');
      }

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(StoreLookPreview), findsNothing);
    });

    testWidgets('a seat shape shows its open and its locked seat side by side', (tester) async {
      phone(tester);
      await tester.pumpWidget(card(ware(svg: 'closed.png'), MallOrBagType.kind, wareType: 31));
      await tester.pump();

      await tester.tap(playButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Open seat'), findsOneWidget);
      expect(find.text('Locked seat'), findsOneWidget);
      final open = tester.getTopLeft(find.text('Open seat'));
      final locked = tester.getTopLeft(find.text('Locked seat'));
      expect((open.dy - locked.dy).abs() < 1, isTrue, reason: 'the two seats are on one line');
      expect((open.dx - locked.dx).abs() > 50, isTrue, reason: 'and next to each other');
    });
  });

  group('the preview', () {
    testWidgets('the purchase button closes it and runs the purchase once', (tester) async {
      phone(tester);
      var bought = 0;
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showStoreLookPreview(context, item: ware(vip: 1), kind: LookPreviewKind.backdrop, onBuy: () => bought++),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Purchase'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(bought, 1);
      expect(find.byType(StoreLookPreview), findsNothing);
    });

    testWidgets('closing it buys nothing', (tester) async {
      phone(tester);
      var bought = 0;
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showStoreLookPreview(context, item: ware(), kind: LookPreviewKind.backdrop, onBuy: () => bought++),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(bought, 0);
    });

    testWidgets('a product with no price offers no purchase', (tester) async {
      phone(tester);
      final noPrice = MallModel.fromJson({'id': 1, 'image_type': '', 'image': 'bg.png'});
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: StoreLookPreview(item: noPrice, kind: LookPreviewKind.backdrop)),
      ));
      await tester.pump();
      expect(find.text('Purchase'), findsNothing);
    });

    testWidgets('the feature that draws the scene replaces the store\'s drawing', (tester) async {
      phone(tester);
      Places.register(
        mallLookPreviewPlace,
        PlaceEntry(id: LookPreviewKind.backdrop, feature: 'drawer', data: {
          'build': (BuildContext context, Map<String, Object?> item) => Text('drawn:${item['image']}'),
        }),
      );
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: StoreLookPreview(item: ware(), kind: LookPreviewKind.backdrop)),
      ));
      await tester.pump();

      expect(find.text('drawn:bg.png'), findsOneWidget);
      expect(find.byType(StoreScene), findsNothing);
      expect(find.text('Purchase'), findsOneWidget, reason: 'the purchase button stays the store\'s');
    });

    testWidgets('an item that another user holds offers no purchase', (tester) async {
      phone(tester);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: StoreLookPreview(item: ware(owned: true), kind: LookPreviewKind.backdrop)),
      ));
      await tester.pump();
      expect(find.text('Purchase'), findsNothing);
    });

    test('only a ware type registered in the store as a backdrop (30) or a seat shape (31) is a scene', () {
      expect(sceneKindOf(30), LookPreviewKind.backdrop);
      expect(sceneKindOf(31), LookPreviewKind.seatShape);
      expect(sceneKindOf(5), isNull);
      StoreKinds.clearForTest();
      expect(sceneKindOf(30), isNull, reason: 'the type is not registered in the store');
    });

    testWidgets('a kind that is not a scene keeps its old tap: no preview', (tester) async {
      phone(tester);
      StoreKinds.register(const _PlainKind(25));
      await tester.pumpWidget(card(ware(), MallOrBagType.kind, wareType: 25));
      await tester.pump();
      await tester.tap(playButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(StoreLookPreview), findsNothing);
    });
  });

  group('from the play button to the purchase', () {
    late _BuyBloc buy;
    late _MallBloc mall;

    setUp(() async {
      await di.reset();
      buy = _BuyBloc();
      mall = _MallBloc();
      di.registerSingleton<MallBuyBloc>(buy);
      di.registerSingleton<MallBloc>(mall);
    });

    tearDown(() async {
      await di.reset();
    });

    testWidgets('the tap on Purchase selects the item, asks the wallet and sends the buy event with the confirmed price', (tester) async {
      phone(tester);
      final asked = <Map<String, Object?>>[];
      Places.register('wallet.confirm_spend', PlaceEntry(id: 'confirm', data: {
        'call': (Map<String, Object?> args) async {
          asked.add(args);
          return {'approved': true, 'price': 44};
        },
      }));
      await tester.pumpWidget(card(ware(), MallOrBagType.kind, wareType: 30));
      await tester.pump();

      await tester.tap(playButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Purchase'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(mall.events.whereType<SelectMallItemEvent>().single.selectedItem?.id, '7');
      expect(asked.single['itemName'], 'Aurora');
      expect(asked.single['price'], 44);
      final sent = buy.events.single as BuyItemEvent;
      expect(sent.idItem, '7');
      expect(sent.price, 44);
    });

    testWidgets('a refusal in the wallet sends nothing', (tester) async {
      phone(tester);
      Places.register('wallet.confirm_spend', PlaceEntry(id: 'confirm', data: {
        'call': (Map<String, Object?> args) async => {'approved': false},
      }));
      await tester.pumpWidget(card(ware(), MallOrBagType.kind, wareType: 30));
      await tester.pump();
      await tester.tap(playButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Purchase'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(buy.events, isEmpty);
    });
  });
}
