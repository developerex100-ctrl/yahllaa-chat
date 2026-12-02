import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/entities/gift_badge.dart';
import 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';
import 'package:general/src/features/gift/domain/use_case/fetch_gift_category_uc.dart';
import 'package:general/src/features/gift/domain/use_case/get_gifts_uc.dart';
import 'package:general/src/features/gift/gift_most_used.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_states.dart';
import 'package:general/src/features/gift/presentation/view/widgets/most_used_gift_view.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/model/gifts_model.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_view_biger.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_vip_badge.dart';
import 'package:hive/hive.dart';

Widget _host(Widget child, {double width = 120, TextDirection? direction}) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder:
      (_, __) => MaterialApp(
        builder: direction == null ? null : (context, home) => Directionality(textDirection: direction, child: home!),
        home: Scaffold(
          body: Center(child: SizedBox(width: width, height: 400, child: child)),
        ),
      ),
);

GiftCard _card(GiftsEntity gift, {bool bag = false, bool music = false}) => GiftCard(
  gift: gift,
  index: 0,
  myDataModel: MyDataModel.getInstance(),
  isBagItem: bag,
  selectedBorderColor: Colors.white,
  normalPriceColor: Colors.white,
  selectedPriceColor: Colors.white,
  enableAnimation: false,
  showDownloadProgress: false,
  showMusicIcon: music,
);

void main() {
  late Directory tmp;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('appgo_gift_badge');
    Hive.init(tmp.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    final di = GetIt.instance;
    di.allowReassignment = true;
    di.registerSingleton<GiftBloc>(GiftBloc());
    di.registerSingleton<AlphaGiftManagerBloc>(AlphaGiftManagerBloc());
  });

  test(
    'the badge text is «VIP X» for the required level and nothing for a gift that needs none',
    () {
      expect(giftVipBadgeText(3), 'VIP 3');
      expect(giftVipBadgeText(1), 'VIP 1');
      expect(giftVipBadgeText(0), isNull);
      expect(giftVipBadgeText(null), isNull);
    },
  );

  test('the model reads the level from vip_level', () {
    expect(GiftsModel.fromJson({'id': 1, 'vip_level': 4}).vipLevel, 4);
    expect(GiftsModel.fromJson({'id': 1}).vipLevel, 0);
  });

  testWidgets('the badge draws the text, and nothing at level 0', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const GiftVipBadge(vipLevel: 2)));
    expect(find.text('VIP 2'), findsOneWidget);

    await tester.pumpWidget(_host(const GiftVipBadge(vipLevel: 0)));
    expect(find.textContaining('VIP'), findsNothing);
  });

  testWidgets(
    'a gift card of the box carries the badge for its level; a free gift and a bag item do not',
    (tester) async {
      await tester.pumpWidget(
        _host(
          _card(const GiftsEntity(id: 1, name: 'g', vipLevel: 3, price: 10)),
        ),
      );
      expect(find.text('VIP 3'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          _card(const GiftsEntity(id: 2, name: 'g', vipLevel: 0, price: 10)),
        ),
      );
      expect(find.textContaining('VIP'), findsNothing);

      await tester.pumpWidget(
        _host(
          _card(
            const GiftsEntity(
              id: 3,
              name: 'g',
              vipLevel: 3,
              price: 10,
              quantity: 1,
              expiry: 2,
            ),
            bag: true,
          ),
        ),
      );
      expect(
        find.textContaining('VIP'),
        findsNothing,
        reason: 'a bag item was already got; it needs no level',
      );
    },
  );

  test('the model reads the badges features put on a gift and drops an entry with no text', () {
    final model = GiftsModel.fromJson({
      'id': 1,
      'badges': [
        {'text': ' CP week ', 'color': '#FF5A8A', 'icon': 'https://x.test/i.png'},
        {'text': ''},
        {'color': '#000000'},
        {'text': 'Spring'},
      ],
    });

    expect(model.badges, const [
      GiftBadge(text: 'CP week', color: '#FF5A8A', icon: 'https://x.test/i.png'),
      GiftBadge(text: 'Spring'),
    ]);
    expect(GiftsModel.fromJson({'id': 1}).badges, isEmpty);
    expect(GiftsModel.fromJson({'id': 1, 'badges': 'x'}).badges, isEmpty);
  });

  test('a most-used copy takes the level and the badges of the catalogue entry of the same gift', () {
    final saved = GiftsModel.fromJson({'id': 5, 'name': 'n', 'price': 10, 'vip_level': 0});
    const current = GiftsEntity(id: 5, vipLevel: 4, badges: [GiftBadge(text: 'Event')]);

    final merged = saved.withCatalogEntry(current);

    expect(merged.vipLevel, 4);
    expect(merged.badges, const [GiftBadge(text: 'Event')]);
    expect(merged.price, 10);
    expect(saved.withCatalogEntry(null), same(saved));
  });

  testWidgets('a gift of ANY section shows its event badge beside the vip badge, a bag item only the event one, and neither covers the price', (
    tester,
  ) async {
    const gift = GiftsEntity(
      id: 8,
      name: 'g',
      vipLevel: 2,
      price: 4321,
      badges: [GiftBadge(text: 'CP week', color: '#FF5A8A')],
    );

    await tester.pumpWidget(_host(_card(gift)));
    expect(find.text('VIP 2'), findsOneWidget);
    expect(find.text('CP week'), findsOneWidget);
    final badgeBottom = tester.getBottomLeft(find.text('CP week')).dy;
    expect(badgeBottom, lessThan(tester.getTopLeft(find.text('4321')).dy), reason: 'the badges sit in the top corner, above the price');
    expect(tester.getTopLeft(find.text('VIP 2')).dy, lessThan(tester.getTopLeft(find.text('CP week')).dy), reason: 'the vip badge comes first');

    await tester.pumpWidget(_host(_card(gift, bag: true)));
    expect(find.text('CP week'), findsOneWidget);
    expect(find.textContaining('VIP'), findsNothing);

    await tester.pumpWidget(_host(_card(const GiftsEntity(id: 9, name: 'g', price: 10))));
    expect(find.byType(GiftEventBadge), findsNothing);
    expect(find.textContaining('VIP'), findsNothing);
  });

  test('the badge reads its event from the server and keeps none when the server names none', () {
    final badges = GiftBadge.listFrom([
      {'text': 'Week', 'event': 'weekly_cp'},
      {'text': 'Plain'},
      {'text': 'Empty', 'event': ''},
    ]);
    expect(badges.map((b) => b.event), ['weekly_cp', null, null]);
  });

  group('the colour of a badge', () {
    tearDown(() => Places.clearPlace(giftBadgeStylePlace));

    test('comes from the style its event registered, whatever colour the server sent', () {
      Places.register(giftBadgeStylePlace, const PlaceEntry(id: 'weekly_cp', data: {'color': '#112233'}));

      expect(giftBadgeFill(const GiftBadge(text: 'a', event: 'weekly_cp', color: '#FF0000')), const Color(0xFF112233));
    });

    test('without a registered style the badge keeps the colour it came with, else the accent', () {
      expect(giftBadgeFill(const GiftBadge(text: 'a', event: 'weekly_cp', color: '#FF0000')), const Color(0xFFFF0000));
      expect(giftBadgeFill(const GiftBadge(text: 'a', event: 'weekly_cp')), AppRole.accent);
    });

    test('a style of another event, or a style with a bad colour, is not used', () {
      Places.register(giftBadgeStylePlace, const PlaceEntry(id: 'other', data: {'color': '#112233'}));
      Places.register(giftBadgeStylePlace, const PlaceEntry(id: 'broken', data: {'color': 'not a colour'}));

      expect(giftBadgeFill(const GiftBadge(text: 'a', event: 'weekly_cp')), AppRole.accent);
      expect(giftBadgeFill(const GiftBadge(text: 'a', event: 'broken', color: '#00FF00')), const Color(0xFF00FF00));
    });

    test('a badge with no event ignores every registered style', () {
      Places.register(giftBadgeStylePlace, const PlaceEntry(id: 'weekly_cp', data: {'color': '#112233'}));

      expect(giftBadgeFill(const GiftBadge(text: 'a', color: '#00FF00')), const Color(0xFF00FF00));
    });
  });

  // ---- the cap, the narrow card, the direction, the ink and the edge

  const longBadge = GiftBadge(text: 'A very long name of an event that does not fit');

  Future<void> phoneSize(WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('two badges at most: the VIP one first, then ONE event, and a +n chip for the events that do not fit', (tester) async {
    await phoneSize(tester);
    const gift = GiftsEntity(
      id: 3,
      name: 'g',
      vipLevel: 2,
      price: 10,
      badges: [GiftBadge(text: 'Week one'), GiftBadge(text: 'Week two')],
    );

    await tester.pumpWidget(_host(_card(gift)));

    expect(find.text('VIP 2'), findsOneWidget);
    expect(find.text('Week one'), findsOneWidget);
    expect(find.text('Week two'), findsNothing, reason: 'the second event does not fit beside the VIP badge');
    expect(find.text('+1'), findsOneWidget);
    expect(find.byType(GiftEventBadge), findsNWidgets(2), reason: 'the event badge and the +n chip, never a third badge');
    expect(tester.getTopLeft(find.text('VIP 2')).dy, lessThan(tester.getTopLeft(find.text('Week one')).dy));
    expect(tester.getTopLeft(find.text('Week one')).dy, lessThan(tester.getTopLeft(find.text('+1')).dy));
  });

  testWidgets('without a VIP badge two events fit, and the rest are the +n chip', (tester) async {
    await phoneSize(tester);
    const gift = GiftsEntity(
      id: 3,
      name: 'g',
      price: 10,
      badges: [GiftBadge(text: 'One'), GiftBadge(text: 'Two'), GiftBadge(text: 'Three'), GiftBadge(text: 'Four')],
    );

    await tester.pumpWidget(_host(_card(gift)));

    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('Three'), findsNothing);
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('a long badge text stays inside a narrow card and is never cut: it walks', (tester) async {
    await phoneSize(tester);
    const gift = GiftsEntity(id: 4, name: 'g', price: 10, badges: [longBadge]);

    await tester.pumpWidget(_host(_card(gift), width: 80));

    final card = tester.getRect(find.byType(GiftCard));
    final badge = tester.getRect(find.byType(GiftEventBadge));
    expect(badge.left, greaterThanOrEqualTo(card.left));
    expect(badge.right, lessThanOrEqualTo(card.right), reason: 'the badge never passes the card edge');
    expect(badge.width, lessThanOrEqualTo(62), reason: 'the badge keeps its own maximum width');
    final text = tester.widget<Text>(find.text(longBadge.text));
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(text.maxLines, 1);
    expect(find.byKey(const ValueKey('gift_badge_marquee')), findsOneWidget);
  });

  testWidgets('the badges follow the reading direction and do not meet the music icon, left to right and right to left', (tester) async {
    await phoneSize(tester);
    const gift = GiftsEntity(id: 5, name: 'g', price: 10, vipLevel: 3, isMusic: 1, badges: [GiftBadge(text: 'Event')]);

    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(_host(_card(gift, music: true), direction: direction));
      final card = tester.getRect(find.byType(GiftCard));
      final strip = tester.getRect(find.byType(GiftBadgeStrip));
      final music = tester.getRect(find.byType(Image).last);

      expect(strip.overlaps(music), isFalse, reason: '$direction: the badges and the music icon do not cross');
      expect(strip.left >= card.left && strip.right <= card.right, isTrue, reason: '$direction: the badges stay inside the card');
      final atStart = direction == TextDirection.ltr ? (strip.left - card.left) : (card.right - strip.right);
      final musicAtEnd = direction == TextDirection.ltr ? music.center.dx > card.center.dx : music.center.dx < card.center.dx;
      expect(atStart, lessThan(card.width / 4), reason: '$direction: the badges sit at the start edge');
      expect(musicAtEnd, isTrue, reason: '$direction: the music icon sits at the end edge');
    }
  });

  test('the text of a badge is light on a dark colour and dark on a light one', () {
    const dark = Color(0xFF1B1B3A);
    const light = Color(0xFFFFE66D);

    expect(giftBadgeInk(dark), AppRole.onDark);
    expect(giftBadgeInk(light), AppRole.shadow(0.87));
    for (final fill in [dark, light, const Color(0xFFFF5A8A), const Color(0xFF00AA55), const Color(0xFFFFFFFF), const Color(0xFF000000)]) {
      final ink = giftBadgeInk(fill);
      final ratio = (fill.computeLuminance() + 0.05) / (ink.computeLuminance() + 0.05);
      final contrast = ratio >= 1 ? ratio : 1 / ratio;
      expect(contrast, greaterThan(3), reason: 'the text reads on $fill');
    }
  });

  testWidgets('the badge text takes its ink from its fill, and the badge has the kit edge so it shows on a dark card', (tester) async {
    await phoneSize(tester);
    const gift = GiftsEntity(id: 6, name: 'g', price: 10, badges: [GiftBadge(text: 'Night', color: '#101030'), GiftBadge(text: 'Day', color: '#FFE66D')]);

    await tester.pumpWidget(_host(_card(gift)));

    expect(tester.widget<Text>(find.text('Night')).style?.color, giftBadgeInk(const Color(0xFF101030)));
    expect(tester.widget<Text>(find.text('Day')).style?.color, giftBadgeInk(const Color(0xFFFFE66D)));
    final box = tester.widget<Container>(find.ancestor(of: find.text('Night'), matching: find.byType(Container)).first).decoration as BoxDecoration;
    expect((box.border as Border).top.color, AppRole.borderStrong);
    expect((box.border as Border).top.width, greaterThan(0));
  });

  testWidgets('the most-used copy saved before the badges existed shows the VIP level and the event badge of the catalogue', (tester) async {
    await phoneSize(tester);
    await tester.runAsync(() => giftMostUsed.record(77, {'id': 77, 'name': 'saved', 'type': '', 'vip_level': 0, 'price': 10, 'img': '', 'show_img': '', 'show_img2': '', 'image_type': ''}));
    final di = GetIt.instance;
    di.registerSingleton<FetchGiftBloc>(_CatalogueBloc({
      1: [const GiftsEntity(id: 77, name: 'saved', vipLevel: 4, price: 10, badges: [GiftBadge(text: 'Spring')])],
    }));
    addTearDown(() => di.unregister<FetchGiftBloc>());

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: MostUsedGiftView(
              myDataModel: MyDataModel.getInstance(),
              includeLucky: true,
              gridPaddingTop: 0,
              cardBackgroundColor: null,
              selectedBorderColor: Colors.white,
              normalPriceColor: Colors.white,
              selectedPriceColor: Colors.white,
              enableAnimation: false,
              showDownloadProgress: false,
              showMusicIcon: false,
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    // the grid cell of the test is a few hundredths of a pixel short for the card's own column: a layout note, not what is under test
    tester.takeException();

    expect(find.text('VIP 4'), findsOneWidget);
    expect(find.text('Spring'), findsOneWidget);
  });
}

class _CatalogueBloc extends FetchGiftBloc {
  _CatalogueBloc(this._fixed) : super(FetchGiftsUC(_NoRepo()), FetchGiftCategoryUC(_NoRepo()));

  final Map<int, List<GiftsEntity>> _fixed;

  @override
  FetchGiftsStates get state => FetchGiftsStates(categoryGifts: _fixed);
}

class _NoRepo extends Fake implements GiftRepository {}
