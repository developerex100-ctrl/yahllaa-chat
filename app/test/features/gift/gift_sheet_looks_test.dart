// The gift sheet (`gift.sheet`), drawn by the look the active theme chose. Pictures: light/dark x ar/en x text scale 1.0/1.3 x width 360/390,
// zero tolerance, recorded on the parent (aeb04d020, where the sheet came from the old variant switch; the pictures of `modern`
// are still the parent's, the classic ones changed in one place: the bag tab is the briefcase icon now).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/entities/gift_category_entity.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_states.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/gift_look.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_base_design.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_modern_design.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_page.dart';
import 'package:general/src/features/gift/presentation/view/widgets/search_textfield.dart';
import 'package:general/src/features/gift/gift_types.dart';

import '../../support/golden_fonts.dart';
import 'gift_level_bar_support.dart';
import 'gift_sheet_look_choice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadGoldenFonts();
    Hive.init(Directory.systemTemp.createTempSync('gift_sheet_looks').path);
    for (final r in giftLooks) {
      lookRegistry.register(r);
    }
  });
  tearDown(() async {
    resetLookChoice();
    AppThemeMode.setForTest(null);
    await di.reset();
  });

  Future<void> draw(WidgetTester tester,
      {required String look, required bool dark, required String lang, required double scale, required double width}) async {
    chooseSheetLook(look);
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 812);
    addTearDown(tester.view.reset);
    registerGiftSheetDependencies();
    di.unregister<FetchGiftBloc>();
    di.registerSingleton<FetchGiftBloc>(SeededFetchGiftBloc(const FetchGiftsStates(
      reqStateGiftCategory: RequestState.loaded,
      giftCategory: [
        GiftCategoryEntity(id: 1, title: 'Popular', type: 'normal'),
        GiftCategoryEntity(id: 2, title: 'Special', type: 'vip'),
      ],
      categoryReqStates: {1: RequestState.loaded, 2: RequestState.loaded},
      categoryGifts: {1: [], 2: []},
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
          body: RepaintBoundary(
            key: const ValueKey('golden'),
            child: GiftScreen(
              myDataModel: const MyDataModel(),
              isSingleUser: true,
              userId: '7',
              userImage: '',
              userName: 'Sara',
              transport: OpenRecipientTransport(),
            ),
          ),
        ),
      ),
    ));
    // Pictures decode off the test clock: wait for them for real, so the icon row is whole in every picture.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // The first picture a process draws differs by a few pixels from the next ones (the loader's first frame), so one is drawn first and not compared.
  testWidgets('golden warm-up', (tester) async {
    await draw(tester, look: 'classic', dark: false, lang: 'en', scale: 1, width: 390);
    await tester.pumpWidget(const SizedBox());
  });

  for (final look in ['classic', 'modern']) {
    for (final dark in [false, true]) {
      for (final lang in ['ar', 'en']) {
        for (final scale in [1.0, 1.3]) {
          for (final width in [360.0, 390.0]) {
            final name = '${look}_${dark ? 'dark' : 'light'}_${lang}_x${scale}_w${width.toInt()}';
            testWidgets('golden $name', (tester) async {
              await draw(tester, look: look, dark: dark, lang: lang, scale: scale, width: width);
              await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/gift_sheet/$name.png'));
              await tester.pumpWidget(const SizedBox());
            });
          }
        }
      }
    }
  }

  group('the point', () {
    Future<void> gone(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
    }

    testWidgets('no look, an unknown look and classic draw the classic sheet; modern draws the modern one', (tester) async {
      for (final look in ['', 'does_not_exist', 'classic']) {
        await draw(tester, look: look, dark: false, lang: 'en', scale: 1, width: 390);
        expect(find.byType(GiftSheetBaseDesign), findsOneWidget, reason: "look '$look'");
        expect(find.byType(GiftSheetModernDesign), findsNothing, reason: "look '$look'");
        await gone(tester);
        await di.reset();
      }
      await draw(tester, look: 'modern', dark: false, lang: 'en', scale: 1, width: 390);
      expect(find.byType(GiftSheetModernDesign), findsOneWidget);
      expect(find.byType(GiftSheetBaseDesign), findsNothing);
      await gone(tester);
    });

    testWidgets('the bag is an icon in every look, never a tab, and the icon opens the bag view', (tester) async {
      for (final look in ['classic', 'modern']) {
        await draw(tester, look: look, dark: false, lang: 'en', scale: 1, width: 390);
        expect(find.byType(GiftBagButton), findsOneWidget, reason: look);
        expect(find.text('Bag Gift'), findsNothing, reason: '$look: no bag tab');
        expect(find.text('Special'), findsOneWidget, reason: '$look: the category tabs stay');
        expect(GiftTabBarWithSearchState.showBagGiftNotifier.value, isFalse);
        await tester.tap(find.byType(GiftBagButton));
        await tester.pump();
        expect(GiftTabBarWithSearchState.showBagGiftNotifier.value, isTrue, reason: look);
        expect(GiftBottomBar.giftType, TypeGift.bag, reason: look);
        await tester.tap(find.byType(GiftBagButton));
        await tester.pump();
        expect(GiftTabBarWithSearchState.showBagGiftNotifier.value, isFalse, reason: look);
        await gone(tester);
        await di.reset();
      }
    });

    testWidgets('the choice changing while the sheet is open draws the other look; a closed gate and an unregistered look draw the classic one', (tester) async {
      await draw(tester, look: 'classic', dark: false, lang: 'en', scale: 1, width: 390);
      Look.apply({GiftSheetLook.point: 'modern'});
      await tester.pump();
      expect(find.byType(GiftSheetModernDesign), findsOneWidget);
      Look.isOpen = () => false;
      Look.apply({GiftSheetLook.point: 'modern', 'other.point': 'x'});
      await tester.pump();
      expect(find.byType(GiftSheetBaseDesign), findsOneWidget);
      Look.isOpen = () => true;
      Look.apply({GiftSheetLook.point: 'modern'});
      await tester.pump();
      final kept = List.of(lookRegistry.all);
      addTearDown(() {
        lookRegistry.clear();
        kept.forEach(lookRegistry.register);
      });
      lookRegistry.clear();
      Look.apply({GiftSheetLook.point: 'classic'});
      await tester.pump();
      Look.apply({GiftSheetLook.point: 'modern'});
      await tester.pump();
      expect(find.byType(GiftSheetBaseDesign), findsOneWidget);
      expect(tester.takeException(), isNull);
      await gone(tester);
    });

    testWidgets('the modern look asks for a fresh level once when it opens, the classic one does not, a switch to modern while open asks', (tester) async {
      var refreshed = 0;
      void watchLevels() => Places.register(
          'levels.refresh',
          PlaceEntry(id: 'levels', data: {
            'call': (Map<String, Object?> args) async {
              if (args['what'] == 'mine') refreshed++;
              return <String, Object?>{};
            },
          }));
      addTearDown(Places.clear);
      watchLevels();
      await draw(tester, look: 'classic', dark: false, lang: 'en', scale: 1, width: 390);
      expect(refreshed, 0);
      Look.apply({GiftSheetLook.point: 'modern'});
      await tester.pump();
      expect(refreshed, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(refreshed, 1, reason: 'once, not on every rebuild');
      await gone(tester);
      await di.reset();
      refreshed = 0;
      await draw(tester, look: 'modern', dark: false, lang: 'en', scale: 1, width: 390);
      expect(refreshed, 1);
      await gone(tester);
    });
  });
}
