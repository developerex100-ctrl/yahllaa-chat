import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/features/banners/banners_params.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/data/model/carousel_model.dart';
import 'package:general/src/features/banners/domain/base_repo/banners_base_repository.dart';
import 'package:general/src/features/banners/domain/entities/carousel_entity.dart';
import 'package:general/src/features/banners/domain/use_case/get_banner_usecase.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_bloc.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_event.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_state.dart';
import 'package:general/src/features/banners/presentation/banner/view/banner_screen.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/banners/presentation/carousel/widgets/carousel_page_view.dart';

class _Repo implements BannersBaseRepository {
  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() async => const Right(BaseResponse<BannerModel>(
        success: true,
        message: '',
        data: BannerModel(
          id: 1,
          title: 't',
          buttonText: '',
          imageUrl: 'banners/dead.png',
          redirectUrl: '',
          isActive: true,
          userEventWinner: '',
          eventType: '',
          cpImage1: '',
          cpImage2: '',
          cpName1: '',
          cpName2: '',
        ),
      ));

  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) async =>
      const Right(BaseResponse<List<CarouselModel>>(success: true, message: '', data: []));
}

/// A 1x1 PNG: the bytes of a picture that is already in the disk cache.
const _png = <int>[
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0, 0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
];

void main() {
  late Directory docs;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('banners_failed_images_hive_').path);
    await AssetCacheManager().initHive();
  });

  setUp(() async {
    await GetIt.instance.reset();
    Places.clear();
    AppFeatures.applyFromJson(null);
    GetIt.instance.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: GetCarouselUc(_Repo())));
    docs = Directory.systemTemp.createTempSync('banners_failed_images_docs_');
    EndPoints.androidPath = docs.path;
    EndPoints.iosPath = docs.path;
    // nothing listens on this port: a picture that is not in the cache fails at once, like a download that never comes back
    EndPoints.setStorageBaseUrl('http://127.0.0.1:9/files/');
  });

  tearDown(() {
    try {
      docs.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the file for a moment.
    }
  });

  /// Puts a picture into the disk cache under the key the widget will look up.
  void cache(String name) {
    final file = File('${AssetCacheManager().getCachePath()}/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(_png);
  }

  /// The downloads are real I/O, so each step lets them finish before the fake clock moves on.
  Future<void> elapse(WidgetTester tester, Duration total) async {
    for (var done = Duration.zero; done < total; done += const Duration(milliseconds: 100)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Moves on until [done] holds (the downloads are real I/O and their speed is the machine's, so a fixed time is a guess): at most 100 s of real
  /// time. The fake clock goes slower than the real one here (20 ms for every 30 ms), so a slow machine gets time to finish a download without the
  /// fake clock running past the opening banner's own 5 s countdown (which would hide a broken skip: the countdown moves on by itself).
  Future<void> until(WidgetTester tester, bool Function() done) async {
    final stop = DateTime.now().add(const Duration(seconds: 100));
    while (!done() && DateTime.now().isBefore(stop)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('the opening banner whose image never loads is skipped after the retries, once', timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    final routes = <String?>[];
    final bloc = BannerBloc(getBannerUseCase: GetBannerUseCase(_Repo()));
    GetIt.instance.registerSingleton<BannerBloc>(bloc);
    bloc.add(StartCountdownEvent());
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        onGenerateRoute: (settings) {
          routes.add(settings.name);
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => settings.name == '/'
                ? const BannerView(
                    state: BannerState(
                      bannerEntity: BannerModel(
                        id: 1,
                        title: 't',
                        buttonText: '',
                        imageUrl: 'banners/dead.png',
                        redirectUrl: '',
                        isActive: true,
                        userEventWinner: '',
                        eventType: '',
                        cpImage1: '',
                        cpImage2: '',
                        cpName1: '',
                        cpName2: '',
                      ),
                      countdown: 5,
                    ),
                  )
                : const SizedBox(),
          );
        },
      ),
    ));
    routes.clear();

    await elapse(tester, const Duration(milliseconds: 1500));
    expect(routes, isEmpty, reason: 'while the retries run the banner is still on screen');

    await until(tester, () => routes.isNotEmpty);
    expect(routes, [Routes.layout], reason: 'the failed image sends the user on to the app before the countdown ends');
    expect(bloc.state.countdown, greaterThan(0), reason: 'it was the skip, not the countdown running out');

    await elapse(tester, const Duration(seconds: 3));
    expect(routes, [Routes.layout], reason: 'and only once');
    bloc.close();
  });

  testWidgets('a carousel image that never loads is reported by its banner id', timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    final failed = <int>[];
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: CarouselPageView(
            sliders: const [CarouselEntity(id: 7, img: 'banners/dead.png', type: 'normal')],
            place: 'first_list',
            onImageFailed: failed.add,
          ),
        ),
      ),
    ));

    await elapse(tester, const Duration(milliseconds: 500));
    expect(failed, isEmpty);
    await until(tester, () => failed.isNotEmpty);
    expect(failed, [7]);
  });

  testWidgets('an image that loads is never reported', (tester) async {
    cache('banners/ok.png');
    final failed = <int>[];
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: CarouselPageView(
            sliders: const [CarouselEntity(id: 7, img: 'banners/ok.png', type: 'normal')],
            place: 'first_list',
            onImageFailed: failed.add,
          ),
        ),
      ),
    ));

    await elapse(tester, const Duration(seconds: 6));
    expect(failed, isEmpty);
  });
}
