// A page that has a strip of banners on top of its list names the place and asks the banners to fill it: PlaceView('banners.strip',
// args: {'place': ...}). The strip asks the server for exactly that place, draws what comes back and draws nothing when nothing does.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/banners/banners_module.dart';
import 'package:general/src/features/banners/banners_params.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/data/model/carousel_model.dart';
import 'package:general/src/features/banners/domain/base_repo/banners_base_repository.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/banner_placements_bridge.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/banners/presentation/carousel/widgets/carousel_page_view.dart';
import 'package:general/src/features/banners/presentation/carousel/widgets/carousel_widget.dart';

class _Repo implements BannersBaseRepository {
  final List<String> asked = [];
  List<CarouselModel> answer = const [CarouselModel(id: 1, img: 'banners/a.png', type: 'normal')];

  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) async {
    asked.add(param.place);
    return Right(BaseResponse<List<CarouselModel>>(success: true, message: '', data: answer));
  }

  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() => throw UnimplementedError();
}

void main() {
  late _Repo repo;
  late Directory docs;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('banner_strip_hive_').path);
    await AssetCacheManager().initHive();
  });

  tearDown(() {
    try {
      docs.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the file for a moment.
    }
  });

  setUp(() async {
    docs = Directory.systemTemp.createTempSync('banner_strip_docs_');
    EndPoints.androidPath = docs.path;
    EndPoints.iosPath = docs.path;
    // nothing listens on this port: a picture that is not in the cache fails at once
    EndPoints.setStorageBaseUrl('http://127.0.0.1:9/files/');
    await GetIt.instance.reset();
    Places.clear();
    AppFeatures.applyFromJson(null);
    repo = _Repo();
  });

  /// The bloc is made inside the test body: an event it handles is then run by the test's own clock.
  void fillThePlaces() {
    if (GetIt.instance.isRegistered<GetCarouselBloc>()) return;
    GetIt.instance.registerSingleton<GetCarouselBloc>(GetCarouselBloc(getCarouselUc: GetCarouselUc(repo)));
    BannerPlacementsBridge(() => GetIt.instance<GetCarouselBloc>()).provide(bannersFeature);
  }

  Future<void> draw(WidgetTester tester, Map<String, Object?> args) async {
    fillThePlaces();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: PlaceView('banners.strip', args: args))),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the strip keeps the kit gap (AppSpace.xs) above itself, so no page has to', (tester) async {
    await draw(tester, {'place': 'first_list'});

    expect(tester.getTopLeft(find.byType(CarouselPageView, skipOffstage: false)).dy, AppSpace.xs.h);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the strip asks the server for the place the page named and draws the answer', (tester) async {
    await draw(tester, {'place': 'first_list'});

    expect(repo.asked, ['first_list']);
    expect(find.byType(CarouselPageView, skipOffstage: false), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('two pages with two names ask for two places', (tester) async {
    await draw(tester, {'place': 'first_list'});
    await tester.pumpWidget(const SizedBox());
    await draw(tester, {'place': 'second_list'});

    expect(repo.asked, ['first_list', 'second_list']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a place with no banner draws nothing', (tester) async {
    repo.answer = const [];
    await draw(tester, {'place': 'first_list'});

    expect(find.byType(CarouselPageView, skipOffstage: false), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a page that names no place gets nothing and asks nothing', (tester) async {
    await draw(tester, const {});

    expect(repo.asked, isEmpty);
    expect(find.byType(CarouselPageView, skipOffstage: false), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  test('the load action asks for the place again', () async {
    fillThePlaces();
    PlaceActions.fire('banners.load', {'place': 'first_list'});
    await pumpEventQueue(times: 50);

    expect(repo.asked, ['first_list']);
  });

  test('the load action shows the spinner only when it is asked to (isLoading), and by default it does', () async {
    fillThePlaces();
    final bloc = GetIt.instance<GetCarouselBloc>();
    final quiet = <RequestState>[];
    final quietSub = bloc.stream.map((s) => s.strip('quiet_list').state).listen(quiet.add);
    PlaceActions.fire('banners.load', {'place': 'quiet_list', 'isLoading': false});
    await pumpEventQueue(times: 50);
    await quietSub.cancel();
    expect(quiet, [RequestState.loaded], reason: 'isLoading false: no loading state in between');

    final loud = <RequestState>[];
    final loudSub = bloc.stream.map((s) => s.strip('loud_list').state).listen(loud.add);
    PlaceActions.fire('banners.load', {'place': 'loud_list'});
    await pumpEventQueue(times: 50);
    await loudSub.cancel();
    expect(loud, [RequestState.loading, RequestState.loaded], reason: 'no isLoading: the spinner is shown');
  });

  testWidgets('a page that changes its place gets a new strip that asks for the new place; the same place keeps its strip', (tester) async {
    fillThePlaces();
    Future<void> show(String place) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: PlaceView('banners.strip', args: {'place': place}))),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await show('first_list');
    final first = tester.state(find.byType(BannerStrip));
    await show('first_list');
    expect(tester.state(find.byType(BannerStrip)), same(first), reason: 'the same place: the same strip, it does not appear twice');

    await show('second_list');
    expect(repo.asked, ['first_list', 'second_list'], reason: 'another place is a new strip: it asked the server for its own banners');
    expect(tester.state(find.byType(BannerStrip)), isNot(same(first)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('one banner has no page dots, two have one dot each', (tester) async {
    repo.answer = const [CarouselModel(id: 1, img: 'banners/a.png', type: 'normal')];
    await draw(tester, {'place': 'first_list'});
    expect(find.byType(CarouselPageView, skipOffstage: false), findsOneWidget);
    expect(find.byType(AnimatedContainer, skipOffstage: false), findsNothing, reason: 'a single banner has nothing to page through');
    await tester.pumpWidget(const SizedBox());

    repo.answer = const [
      CarouselModel(id: 1, img: 'banners/a.png', type: 'normal'),
      CarouselModel(id: 2, img: 'banners/b.png', type: 'normal'),
    ];
    await draw(tester, {'place': 'second_list'});
    expect(find.byType(AnimatedContainer, skipOffstage: false), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the strip keeps the kit side margin on both sides, whichever page draws it', (tester) async {
    await draw(tester, {'place': 'first_list'});
    final margin = ScreenUtil().setWidth(AppSpace.lg);
    final screen = tester.view.physicalSize.width / tester.view.devicePixelRatio;

    final box = find.byType(CarouselPageView, skipOffstage: false);
    expect(tester.getTopLeft(box).dx, closeTo(margin, 0.5));
    expect(screen - tester.getTopRight(box).dx, closeTo(margin, 0.5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an event banner picture takes the strip width, not the screen width', (tester) async {
    repo.answer = const [CarouselModel(id: 1, img: 'banners/a.png', type: 'event')];
    await draw(tester, {'place': 'first_list'});

    final strip = tester.getSize(find.byType(CarouselPageView, skipOffstage: false)).width;
    final picture = tester.widget<ImageViewWidget>(find.descendant(of: find.byType(EventSliderItem, skipOffstage: false), matching: find.byType(ImageViewWidget, skipOffstage: false)));
    expect(picture.width, closeTo(strip, 0.5));
    await tester.pumpWidget(const SizedBox());
  });
}
