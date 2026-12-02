// The banner strip's look point (`banners_splash.carousel`): the strip is drawn by the look the active theme chose: `classic` (the
// default) or `compact`. Pictures of the strip are pinned with goldens: light/dark x ar/en x text scale 1.0/1.3 x width 360/390,
// zero tolerance, recorded on the parent (c1e55229b, where the look came from the theme's style tokens) and still green after it. The strip has no text, so the
// font does not matter: what the pictures hold is the box, the radius, the height, the dots and where they sit (in the
// right-to-left page they sit on the other side).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/banners/banners_module.dart';
import 'package:general/src/features/banners/banners_params.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/data/model/carousel_model.dart';
import 'package:general/src/features/banners/domain/base_repo/banners_base_repository.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/banners/presentation/carousel/carousel_style.dart';
import 'package:general/src/features/banners/presentation/carousel/widgets/carousel_page_view.dart';
import 'package:general/src/features/banners/presentation/carousel/widgets/carousel_widget.dart';
import '../../support/settle_cache_spaces.dart';


class _Repo implements BannersBaseRepository {
  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) async =>
      Right(BaseResponse<List<CarouselModel>>(success: true, message: '', data: [
        for (var i = 1; i <= 3; i++) CarouselModel(id: i, img: '', type: 'event'),
      ]));

  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() => throw UnimplementedError();
}

/// Chooses the look of the strip: 'classic' or 'compact'.
void chooseLook(String look) {
  // '' = no look chosen at all
  Look.apply(look.isEmpty ? const <String, String>{} : {CarouselStyle.point: look});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory docs;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('banners_looks_hive_').path);
    await AssetCacheManager().initHive();
    BannersModule().registerDependencies(GetIt.instance);
  });

  setUp(() async {
    docs = Directory.systemTemp.createTempSync('banners_looks_docs_');
    EndPoints.androidPath = docs.path;
    EndPoints.iosPath = docs.path;
    EndPoints.setStorageBaseUrl('http://127.0.0.1:9/files/');
    await GetIt.instance.reset();
    Places.clear();
    AppFeatures.applyFromJson(null);
  });

  tearDown(() async {
    await settleCacheSpaces();
    Look.reset();
    AppThemeMode.setForTest(null);
    try {
      docs.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the file for a moment.
    }
  });

  Future<void> draw(WidgetTester tester, {required String look, required bool dark, required String lang, required double scale, required double width}) async {
    chooseLook(look);
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 812);
    addTearDown(tester.view.reset);
    GetIt.instance.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: GetCarouselUc(_Repo())));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child!),
        ),
        home: Scaffold(
          backgroundColor: dark ? const Color(0xFF202020) : const Color(0xFFEFEFEF),
          body: RepaintBoundary(
            key: const ValueKey('golden'),
            child: Align(alignment: Alignment.topCenter, heightFactor: 1, child: BannerStrip(place: 'first_list')),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  group('the point', () {
    double strip(WidgetTester tester) => tester.getSize(find.byType(CarouselPageView, skipOffstage: false)).height;

    testWidgets('classic is 110 high and compact 100 (before ScreenUtil scaling)', (tester) async {
      await draw(tester, look: 'classic', dark: false, lang: 'en', scale: 1, width: 390);
      final classic = strip(tester);
      await tester.pumpWidget(const SizedBox());
      await GetIt.instance.reset();
      await draw(tester, look: 'compact', dark: false, lang: 'en', scale: 1, width: 390);
      expect(classic, 110.h);
      expect(strip(tester), 100.h);
      await tester.pumpWidget(const SizedBox());
    });

    /// What the page view really draws: the corner radius and the dots (active, inactive, height).
    ({BorderRadiusGeometry radius, double active, double inactive, double dotHeight}) drawn(WidgetTester tester) {
      final clip = tester.widget<ClipRRect>(find.descendant(of: find.byType(CarouselPageView, skipOffstage: false), matching: find.byType(ClipRRect), skipOffstage: false).first);
      final dots = tester.widgetList<AnimatedContainer>(find.descendant(of: find.byType(CarouselPageView, skipOffstage: false), matching: find.byType(AnimatedContainer), skipOffstage: false)).toList();
      expect(dots.length, 3, reason: 'one dot per banner');
      return (radius: clip.borderRadius, active: dots[0].constraints!.maxWidth, inactive: dots[1].constraints!.maxWidth, dotHeight: dots[0].constraints!.maxHeight);
    }

    testWidgets('the page view draws the chosen look, and the classic one when none is chosen or the chosen one is unknown', (tester) async {
      final classic = CarouselStyle.base;
      final compact = CarouselStyle.compact;
      for (final look in ['', 'does_not_exist', 'classic']) {
        await draw(tester, look: look, dark: false, lang: 'en', scale: 1, width: 390);
        final d = drawn(tester);
        expect(d.radius, classic.radius.radius, reason: "look '$look': the corners");
        expect([d.active, d.inactive, d.dotHeight], [classic.activeDotWidth, classic.inactiveDotWidth, classic.dotHeight], reason: "look '$look': the dots");
        await tester.pumpWidget(const SizedBox());
        await GetIt.instance.reset();
      }
      await draw(tester, look: 'compact', dark: false, lang: 'en', scale: 1, width: 390);
      final d = drawn(tester);
      expect(d.radius, compact.radius.radius);
      expect([d.active, d.inactive, d.dotHeight], [compact.activeDotWidth, compact.inactiveDotWidth, compact.dotHeight]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a look nobody knows draws the default', (tester) async {
      await draw(tester, look: 'does_not_exist', dark: false, lang: 'en', scale: 1, width: 390);
      expect(strip(tester), 110.h);
      expect(CarouselStyle.of(), same(CarouselStyle.base));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a look that is chosen but no longer registered draws the default, without an exception', (tester) async {
      final kept = List.of(lookRegistry.all);
      addTearDown(() {
        lookRegistry.clear();
        kept.forEach(lookRegistry.register);
      });
      lookRegistry.clear();
      await draw(tester, look: 'compact', dark: false, lang: 'en', scale: 1, width: 390);
      expect(strip(tester), 110.h);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a closed gate draws the default; the choice changing while the strip is open draws again', (tester) async {
      await draw(tester, look: 'compact', dark: false, lang: 'en', scale: 1, width: 390);
      expect(strip(tester), 100.h);
      Look.isOpen = () => false;
      Look.apply({CarouselStyle.point: 'compact', 'other.point': 'x'});
      await tester.pump();
      expect(strip(tester), 110.h);
      Look.isOpen = () => true;
      Look.apply({CarouselStyle.point: 'classic'});
      await tester.pump();
      expect(strip(tester), 110.h);
      Look.apply({CarouselStyle.point: 'compact'});
      await tester.pump();
      expect(strip(tester), 100.h);
      await tester.pumpWidget(const SizedBox());
    });

    test('the point is the one the server declares and the values of compact are the old naqi ones', () {
      expect(CarouselStyle.point, 'banners_splash.carousel');
      const c = CarouselStyle.compact;
      expect([c.radius, c.height, c.autoPlayInterval, c.autoPlayAnimationDuration, c.indicatorStart, c.indicatorBottom, c.indicatorEnd, c.activeDotWidth, c.inactiveDotWidth, c.dotHeight],
          [5, 100, const Duration(seconds: 3), const Duration(milliseconds: 400), 0, -4, 0, 10, 10, 4]);
      const b = CarouselStyle.base;
      expect(b.radius, AppRadius.lg);
      expect([b.height, b.autoPlayInterval, b.autoPlayAnimationDuration, b.indicatorStart, b.indicatorBottom, b.indicatorEnd, b.activeDotWidth, b.inactiveDotWidth, b.dotHeight],
          [110, const Duration(seconds: 5), const Duration(milliseconds: 600), 15, 2, null, 12, 8, 8]);
    });
  });

  for (final look in ['classic', 'compact']) {
    for (final dark in [false, true]) {
      for (final lang in ['ar', 'en']) {
        for (final scale in [1.0, 1.3]) {
          for (final width in [360.0, 390.0]) {
            final name = '${look}_${dark ? 'dark' : 'light'}_${lang}_x${scale}_w${width.toInt()}';
            testWidgets('golden $name', (tester) async {
              await draw(tester, look: look, dark: dark, lang: lang, scale: scale, width: width);
              expect(find.byType(CarouselPageView, skipOffstage: false), findsOneWidget);
              await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/banners_carousel/$name.png'));
              await tester.pumpWidget(const SizedBox());
            });
          }
        }
      }
    }
  }
}
