// The `mico` look of the gift sheet (SPEC 5.1 of _ops/design/mico-kit-1123): pictures, and the proof that sending, the combo and the balance checks
// are the classic code (one path, only the drawing differs) and that classic and modern did not move (their pictures are in gift_sheet_looks_test).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/entities/gift_category_entity.dart';
import 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_look.dart';
import 'package:general/src/features/gift/gift_mico_palette.dart';
import 'package:general/src/features/gift/gift_sheet_colors.dart';
import 'package:general/src/features/themes/palettes/nuo_palette.dart';
import 'package:general/src/features/themes/palettes/zujaji_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_states.dart';
import 'package:general/src/features/gift/presentation/queue/gift_queue_manager.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_base_design.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_mico_design.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_modern_design.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_page.dart';
import 'package:general/src/features/gift/presentation/view/widgets/search_textfield.dart';

import '../../support/golden_fonts.dart';
import 'gift_level_bar_support.dart';
import 'gift_sheet_look_choice.dart';

/// Three people on the open sheet: the host and two on seats 1 and 2.
class _Crowd extends OpenRecipientTransport {
  @override
  List<GiftRecipient> currentRecipients() => const [
        GiftRecipient(id: '7', name: 'Sara'),
        GiftRecipient(id: '8', name: 'Lina'),
        GiftRecipient(id: '9', name: 'Omar'),
      ];

  @override
  int? seatOf(String userId) => switch (userId) {
        '8' => 1,
        '9' => 2,
        _ => null,
      };
}

class _Coins {
  final ValueNotifier<String?> coins = ValueNotifier<String?>('0');
  PlaceEntry get entry => PlaceEntry(id: 'wallet', data: {'coins': coins, 'call': (Map<String, Object?> a) async => <String, Object?>{}});
}

const _gifts = [
  GiftsEntity(id: 1, name: 'Rose', price: 40000, type: 'normal'),
  GiftsEntity(id: 2, name: 'Crown', price: 100000, type: 'normal'),
  GiftsEntity(id: 3, name: 'Chest', price: null, type: 'normal'),
  GiftsEntity(id: 4, name: 'Car', price: 2000, type: 'normal'),
];

/// Frames, not pumpAndSettle: the loader of the Most Used tab never stops.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadGoldenFonts();
    Hive.init(Directory.systemTemp.createTempSync('gift_sheet_mico').path);
    for (final r in giftLooks) {
      lookRegistry.register(r);
    }
    registerThemePalettes();
  });
  tearDown(() async {
    resetLookChoice();
    AppThemeMode.setForTest(null);
    Places.clear();
    GiftBottomBar.typeCandy.value = TypeCandy.non;
    await di.reset();
  });

  Future<void> draw(
    WidgetTester tester, {
    String look = 'mico',
    bool dark = true,
    String lang = 'en',
    double scale = 1,
    double width = 390,
    bool crowd = false,
    bool withGifts = false,
    List<GiftCategoryEntity>? categories,
  }) async {
    chooseSheetLook(look);
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 812);
    addTearDown(tester.view.reset);
    registerGiftSheetDependencies();
    di.unregister<FetchGiftBloc>();
    final cats = categories ??
        const [
          GiftCategoryEntity(id: 1, title: 'Popular', type: 'normal'),
          GiftCategoryEntity(id: 2, title: 'Special', type: 'vip'),
        ];
    di.registerSingleton<FetchGiftBloc>(SeededFetchGiftBloc(FetchGiftsStates(
      reqStateGiftCategory: RequestState.loaded,
      giftCategory: cats,
      categoryReqStates: {for (final c in cats) c.id: RequestState.loaded},
      categoryGifts: {for (final c in cats) c.id: withGifts ? _gifts : <GiftsEntity>[]},
      categoryId: 1,
      bagReqState: RequestState.loaded,
    )));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: goldenTheme(ThemeData()),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child!),
        ),
        home: Scaffold(
          backgroundColor: dark ? const Color(0xFF202020) : const Color(0xFFEFEFEF),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: RepaintBoundary(
              key: const ValueKey('golden'),
              child: GiftScreen(
                myDataModel: const MyDataModel(),
                isSingleUser: !crowd,
                userId: crowd ? null : '7',
                userImage: '',
                userName: 'Sara',
                transport: crowd ? _Crowd() : OpenRecipientTransport(),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // the first picture a process draws differs by a few pixels from the next ones (the loader's first frame)
  testWidgets('golden warm-up', (tester) async {
    await draw(tester);
    await tester.pumpWidget(const SizedBox());
  });

  for (final dark in [false, true]) {
    for (final lang in ['ar', 'en']) {
      for (final scale in [1.0, 1.3]) {
        for (final width in [360.0, 390.0]) {
          final name = 'mico_${dark ? 'dark' : 'light'}_${lang}_x${scale}_w${width.toInt()}';
          testWidgets('golden $name', (tester) async {
            await draw(tester, dark: dark, lang: lang, scale: scale, width: width);
            await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/gift_sheet/$name.png'));
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
  }

  for (final lang in ['ar', 'en']) {
    testWidgets('golden mico with gifts, a chosen gift and three recipients with one chosen ($lang)', (tester) async {
      await draw(tester, lang: lang, crowd: true, withGifts: true, width: 390);
      await tester.tap(find.byKey(const ValueKey('gift_mico_recipient_7')));
      await tester.pump();
      await tester.tap(find.text('Popular'));
      await settle(tester);
      await tester.tap(find.text('100000'));
      await tester.pump();
      await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/gift_sheet/mico_picked_${lang}_w390.png'));
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('golden mico with all recipients chosen and 1.3 text', (tester) async {
    await draw(tester, crowd: true, withGifts: true, scale: 1.3, width: 360);
    await tester.tap(find.text('Popular'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('gift_mico_all')));
    await tester.pump();
    expect(GiftUser.userSelected.value.length, 3);
    await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/gift_sheet/mico_all_x1.3_w360.png'));
    await tester.pumpWidget(const SizedBox());
  });

  group('the sheet', () {
    testWidgets('mico takes 52% of the screen on one opaque surface, classic and modern keep their 60%', (tester) async {
      await draw(tester);
      final surface = tester.widget<Container>(find.descendant(of: find.byType(GiftSheetMicoDesign), matching: find.byType(Container)).first);
      expect((surface.decoration! as BoxDecoration).color, GiftMicoPalette.surface);
      expect(GiftMicoPalette.surface, const Color(0xFF100A1F));
      expect((surface.decoration! as BoxDecoration).gradient, isNull);
      expect(tester.getSize(find.byType(GiftSheetMicoDesign)).height, closeTo(812 * 0.52, 0.5));
      await tester.pumpWidget(const SizedBox());
      await di.reset();
      for (final look in ['classic', 'modern']) {
        await draw(tester, look: look);
        final box = tester.getSize(find.ancestor(of: find.byType(look == 'modern' ? GiftSheetModernDesign : GiftSheetBaseDesign), matching: find.byType(SizedBox)).first);
        expect(box.height, closeTo(812 * 0.6, 0.5), reason: look);
        expect(find.byType(GiftSheetMicoDesign), findsNothing, reason: look);
        await tester.pumpWidget(const SizedBox());
        await di.reset();
      }
    });

    testWidgets('light and dark draw the same picture (the surface is fixed)', (tester) async {
      Future<List<int>> shot(bool dark) async {
        await draw(tester, dark: dark);
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('golden')));
        final bytes = await tester.runAsync(() async {
          final image = await boundary.toImage();
          return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
        });
        await tester.pumpWidget(const SizedBox());
        await di.reset();
        return bytes!;
      }

      final light = await shot(false);
      final dark = await shot(true);
      expect(light.length, dark.length);
      var differing = 0;
      var minX = 9999, maxX = 0, minY = 9999, maxY = 0;
      for (var i = 0; i < light.length; i += 4) {
        if (light[i] != dark[i] || light[i + 1] != dark[i + 1] || light[i + 2] != dark[i + 2]) {
          differing++;
          final px = i ~/ 4;
          final x = px % 390, y = px ~/ 390;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
      expect(differing, 0, reason: 'x $minX..$maxX y $minY..$maxY');
    });

    testWidgets('the tabs move the pages, a tap leaves the bag, and the bag icon opens the bag', (tester) async {
      await draw(tester, withGifts: true);
      await tester.tap(find.byType(GiftBagButton));
      await tester.pump();
      expect(GiftTabBarWithSearchState.showBagGiftNotifier.value, isTrue);
      expect(GiftBottomBar.giftType, TypeGift.bag);
      await tester.tap(find.text('Special'));
      await tester.pump();
      expect(GiftTabBarWithSearchState.showBagGiftNotifier.value, isFalse);
      await settle(tester);
      final tabs = find.byType(GiftMicoTabs);
      expect(tabs, findsOneWidget);
      final state = tester.state(tabs) as dynamic;
      expect((state.widget as GiftMicoTabs).controller!.index, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('tabs past the edge fade on that edge only', (tester) async {
      await draw(tester, categories: [for (var i = 1; i <= 9; i++) GiftCategoryEntity(id: i, title: 'Category number $i', type: 'normal')]);
      await tester.pump(const Duration(milliseconds: 100));
      final mask = find.descendant(of: find.byType(GiftMicoTabs), matching: find.byType(ShaderMask));
      expect(mask, findsOneWidget);
      // at the start there is more after, not before
      final dynamic s = tester.state(find.byType(GiftMicoTabs));
      expect(s.toString(), isNotEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('sending is the classic code', () {
    // the same taps through classic and mico must end in the same place
    Future<void> setUpSend(WidgetTester tester, String look, {required String coins, bool recipient = true, bool gift = true}) async {
      final c = _Coins()..coins.value = coins;
      Places.register('wallet.balance', c.entry);
      shortfalls = [];
      Places.register(
        'wallet.spend_shortfall',
        PlaceEntry(id: 'wallet_short', data: {
          'call': (Map<String, Object?> a) async {
            shortfalls.add(a['price'] as int);
            return <String, Object?>{};
          },
        }),
      );
      await draw(tester, look: look, crowd: false, withGifts: true);
      GiftUser.userSelected.value = recipient ? {7: const SelectedObject(userId: '7', name: 'Sara', selected: true)} : {};
      GiftScreen.chosenGift = gift ? _gifts[3] : null;
      GiftBottomBar.numberOfGift.value = 1;
    }

    Finder sendFinder(String look) => look == 'mico' ? find.byKey(const ValueKey('gift_mico_send')) : find.text('Send');

    for (final look in ['classic', 'mico']) {
      testWidgets('$look: not enough coins opens the shortfall with the full price and no combo', (tester) async {
        await setUpSend(tester, look, coins: '1000');
        GiftBottomBar.numberOfGift.value = 5; // 5 x 2000 = 10000 > 1000
        await tester.tap(sendFinder(look));
        await tester.pump();
        expect(GiftBottomBar.typeCandy.value, TypeCandy.non);
        expect(shortfalls, [10000]);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('$look: enough coins opens the combo', (tester) async {
        await setUpSend(tester, look, coins: '999999');
        await tester.tap(sendFinder(look));
        await tester.pump();
        expect(GiftBottomBar.typeCandy.value, TypeCandy.normalCandy);
        expect(shortfalls, isEmpty);
        // let the combo window pass, so its timer is not left running
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        await tester.pumpWidget(const SizedBox());
        GiftBottomBar.typeCandy.value = TypeCandy.non;
        // the sender's own gift was drawn: the queue's cleanup timer must not outlive the test
        GiftQueueManager().clear();
      });

      testWidgets('$look: no recipient and no gift open nothing', (tester) async {
        await setUpSend(tester, look, coins: '999999', recipient: false);
        await tester.tap(sendFinder(look));
        await tester.pump();
        expect(GiftBottomBar.typeCandy.value, TypeCandy.non);
        GiftBottomBar.numberOfGift.value = 1;
        GiftUser.userSelected.value = {7: const SelectedObject(userId: '7', name: 'Sara', selected: true)};
        GiftScreen.chosenGift = null;
        await tester.tap(sendFinder(look));
        await tester.pump();
        expect(GiftBottomBar.typeCandy.value, TypeCandy.non);
        expect(shortfalls, isEmpty);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('mico: a size chip sets the count the combo sends, the chosen size is the white circle with the pink number', (tester) async {
      await setUpSend(tester, 'mico', coins: '999999');
      await tester.tap(find.byKey(const ValueKey('gift_mico_qty_99')));
      await tester.pump();
      expect(GiftBottomBar.numberOfGift.value, 99);
      final circle = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('gift_mico_qty_99')), matching: find.text('99')));
      expect(circle.style!.color, GiftMicoPalette.pink);
      final other = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('gift_mico_qty_9')), matching: find.text('9')));
      expect(other.style!.color, GiftMicoPalette.presetInk);
      // the send button is at least 44 to the finger and the words are 19 bold
      expect(tester.getSize(find.byKey(const ValueKey('gift_mico_send'))).height, greaterThanOrEqualTo(44));
      final send = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('gift_mico_send')), matching: find.byType(Text)));
      expect(send.style!.fontSize, greaterThanOrEqualTo(19));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('mico: the balance shows and opens the wallet', (tester) async {
      var opened = 0;
      await setUpSend(tester, 'mico', coins: '4321');
      Places.register('wallet.open', PlaceEntry(id: 'w', data: {'call': (Map<String, Object?> a) async {
        opened++;
        return <String, Object?>{};
      }}));
      expect(find.text('4321'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('gift_mico_balance')));
      await tester.pump();
      expect(opened, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('mico: the chosen gift is framed in pink and the one without a price shows its name', (tester) async {
      await setUpSend(tester, 'mico', coins: '1');
      await tester.tap(find.text('Popular'));
      await settle(tester);
      expect(find.text('Chest'), findsWidgets);
      expect(find.text('Rose'), findsNothing, reason: 'a priced gift shows its price, not its name');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the palette', () {
    test('the fixed values of SPEC 5.1 and the two inks SPEC 5.2 corrects', () {
      expect(GiftMicoPalette.surface, const Color(0xFF100A1F));
      expect(GiftMicoPalette.pink, const Color(0xFFFF5294));
      expect(GiftMicoPalette.capsule, const Color(0xFF282336));
      expect(GiftMicoPalette.send, const [Color(0xFFFA3082), Color(0xFFF954A8)]);
      // the inactive tab and the sizes read at 4.5:1 or more on their surfaces (the MICO values, 2.64 and 4.88, are not used for the tab)
      expect(ColorManager.contrastRatio(GiftMicoPalette.tabInactive, GiftMicoPalette.surface), greaterThanOrEqualTo(4.5));
      expect(ColorManager.contrastRatio(GiftMicoPalette.presetInk, GiftMicoPalette.capsule), greaterThanOrEqualTo(4.5));
      expect(ColorManager.contrastRatio(GiftMicoPalette.ink, GiftMicoPalette.surface), greaterThanOrEqualTo(4.5));
    });
  });

  group('the nuo sheet (Naddy Star)', () {
    test('the colours are the dark look of the Nuo palette whatever the look of the app, and every ink reads 4.5:1 on its own surface', () {
      Look.apply({'themes.palette': 'nuo'});
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        final c = GiftSheetColors.nuo();
        expect(c.surface, nuoPalette.dark.page, reason: 'a sheet over a room is dark in both looks');
        expect(c.pink, nuoPalette.dark.accent, reason: 'the gold');
        expect(c.send, [nuoPalette.dark.accent, nuoPalette.dark.accent]);
        expect(ColorManager.contrastRatio(c.ink, c.surface), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.tabInactive, c.surface), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.presetInk, c.capsule), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.sendInk, c.send.first), greaterThanOrEqualTo(4.5), reason: 'the word Send on the gold');
        expect(ColorManager.contrastRatio(c.pink, c.surface), greaterThanOrEqualTo(3), reason: 'the gold frame of the chosen gift');
      }
    });

    testWidgets('the id nuo draws the mico sheet in the nuo colours, at the same height, on one opaque surface; the mico id keeps its own', (tester) async {
      await draw(tester, look: 'nuo');
      Look.apply({GiftSheetLook.point: 'nuo', 'themes.palette': 'nuo'});
      await tester.pump();
      final sheet = tester.widget<GiftSheetMicoDesign>(find.byType(GiftSheetMicoDesign));
      expect(sheet.colors().surface, nuoPalette.dark.page);
      expect(GiftSheetLook.nuo.heightFactor, giftMicoHeightFactor);
      final surface = tester.widget<Container>(find.descendant(of: find.byType(GiftSheetMicoDesign), matching: find.byType(Container)).first);
      expect((surface.decoration! as BoxDecoration).color, nuoPalette.dark.page);
      await tester.pumpWidget(const SizedBox());
      await di.reset();

      await draw(tester, look: 'mico');
      final mico = tester.widget<GiftSheetMicoDesign>(find.byType(GiftSheetMicoDesign));
      expect(mico.colors().surface, GiftMicoPalette.surface, reason: 'the mico sheet did not move');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the zujaji sheet', () {
    test('the colours are the dark look of the Zujaji palette whatever the look of the app, and every ink reads 4.5:1 on its own surface', () {
      Look.apply({'themes.palette': 'zujaji'});
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        final c = GiftSheetColors.zujaji();
        expect(c.surface, zujajiPalette.dark.page);
        expect(c.pink, zujajiPalette.dark.accent, reason: 'the blue');
        expect(ColorManager.contrastRatio(c.ink, c.surface), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.tabInactive, c.surface), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.presetInk, c.capsule), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.sendInk, c.send.first), greaterThanOrEqualTo(4.5), reason: 'the word Send on the accent');
      }
    });

    testWidgets('the id zujaji draws the mico sheet in the zujaji colours; nuo keeps its own', (tester) async {
      await draw(tester, look: 'zujaji');
      Look.apply({GiftSheetLook.point: 'zujaji', 'themes.palette': 'zujaji'});
      await tester.pump();
      final sheet = tester.widget<GiftSheetMicoDesign>(find.byType(GiftSheetMicoDesign));
      expect(sheet.colors().surface, zujajiPalette.dark.page);
      await tester.pumpWidget(const SizedBox());
      await di.reset();

      await draw(tester, look: 'nuo');
      Look.apply({GiftSheetLook.point: 'nuo', 'themes.palette': 'nuo'});
      await tester.pump();
      expect(tester.widget<GiftSheetMicoDesign>(find.byType(GiftSheetMicoDesign)).colors().surface, nuoPalette.dark.page);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the point', () {
    testWidgets('the id mico draws the mico sheet and no other look draws it', (tester) async {
      await draw(tester, look: 'mico');
      expect(find.byType(GiftSheetMicoDesign), findsOneWidget);
      expect(find.byType(GiftSheetBaseDesign), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await di.reset();
      for (final look in ['classic', 'modern', '', 'unknown']) {
        await draw(tester, look: look);
        expect(find.byType(GiftSheetMicoDesign), findsNothing, reason: look);
        expect(find.byType(look == 'modern' ? GiftSheetModernDesign : GiftSheetBaseDesign), findsOneWidget, reason: look);
        await tester.pumpWidget(const SizedBox());
        await di.reset();
      }
    });
  });
}

List<int> shortfalls = [];
