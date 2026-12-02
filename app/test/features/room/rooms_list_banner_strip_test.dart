// The rooms list has one strip of banners on top, named `rooms_list` (the place the voice rooms announce on the server). The list asks the
// banners feature to fill it: PlaceView('banners.strip', args: {'place': 'rooms_list'}), and a pull-to-refresh asks for it again with
// PlaceActions.fire('banners.load', {'place': 'rooms_list'}). It names none of the old home slots (home.top_slot, home.middle_slot,
// home.slots_load). The test reads the two files the list is made of, takes the name out of them, and runs that name through the real
// strip and the real load place.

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

class _Repo implements BannersBaseRepository {
  final List<String> asked = [];

  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) async {
    asked.add(param.place);
    return const Right(BaseResponse<List<CarouselModel>>(
      success: true,
      message: '',
      data: [CarouselModel(id: 1, img: 'banners/a.png', type: 'normal')],
    ));
  }

  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() => throw UnimplementedError();
}

const _listFiles = [
  'lib/src/features/room/presentation/home_rooms/view/all_view_body.dart',
  'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
];

String _source(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  late _Repo repo;
  late Directory docs;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('rooms_strip_hive_').path);
    await AssetCacheManager().initHive();
  });

  setUp(() async {
    docs = Directory.systemTemp.createTempSync('rooms_strip_docs_');
    EndPoints.androidPath = docs.path;
    EndPoints.iosPath = docs.path;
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

  tearDown(() {
    try {
      docs.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the file for a moment.
    }
  });

  group('the files of the rooms list', () {
    for (final path in _listFiles) {
      final name = path.split('/').last;

      test('$name draws the rooms_list strip and names none of the old home slots', () {
        final src = _source(path);

        expect(src.contains("PlaceView('banners.strip', args: {'place': 'rooms_list'})"), isTrue, reason: '$name draws no strip');
        for (final old in ['home.top_slot', 'home.middle_slot', 'home.slots_load']) {
          expect(src.contains(old), isFalse, reason: '$name still names $old');
        }
      });

      test('$name refreshes the strip with banners.load for rooms_list', () {
        final src = _source(path);

        expect(src.contains("PlaceActions.fire('banners.load', {'place': 'rooms_list'})"), isTrue, reason: '$name does not reload the strip');
        expect(RegExp(r"banners\.load', \{'place': '(?!rooms_list)").hasMatch(src), isFalse, reason: '$name reloads another place');
      });
    }

    test('the page that is the list of the rooms has exactly one strip, not a top one and a middle one', () {
      expect(RegExp("banners.strip").allMatches(_source(_listFiles.first)).length, 1);
    });
  });

  group('the name the list uses, through the real strip and the real load place', () {
    final place = RegExp(r"PlaceView\('banners\.strip', args: \{'place': '([a-z_]+)'\}")
        .firstMatch(_source(_listFiles.first))!
        .group(1)!;

    testWidgets('the strip asks the server for rooms_list and draws the answer', (tester) async {
      fillThePlaces();
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: PlaceView('banners.strip', args: {'place': place}))),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(place, 'rooms_list');
      expect(repo.asked, ['rooms_list']);
      expect(find.byType(CarouselPageView, skipOffstage: false), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a pull-to-refresh asks the server for rooms_list again', (tester) async {
      fillThePlaces();
      await tester.runAsync(() async {
        PlaceActions.fire('banners.load', {'place': place});
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });

      expect(repo.asked, ['rooms_list']);
    });
  });
}
