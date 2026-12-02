import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/web_view/web_view_routes.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/banners/banners_module.dart';
import 'package:general/src/features/banners/banners_params.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/data/model/carousel_model.dart';
import 'package:general/src/features/banners/domain/base_repo/banners_base_repository.dart';
import 'package:general/src/features/banners/domain/entities/carousel_entity.dart';
import 'package:general/src/features/banners/domain/use_case/get_banner_usecase.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_bloc.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_event.dart';
import 'package:general/src/features/banners/presentation/carousel/dead_images.dart';
import 'package:general/src/features/banners/presentation/carousel/open_banner_link.dart';

BannerModel _banner(int id, {String image = 'banners/a.png'}) => BannerModel(
      id: id,
      title: 't',
      buttonText: '',
      imageUrl: image,
      redirectUrl: '',
      isActive: true,
      userEventWinner: '',
      eventType: '',
      cpImage1: '',
      cpImage2: '',
      cpName1: '',
      cpName2: '',
    );

class _Repo implements BannersBaseRepository {
  int bannerId = 1;
  Completer<void>? gate;
  List<CarouselModel> carousels = const [];

  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() async {
    await (gate?.future ?? Future<void>.value());
    return Right(BaseResponse<BannerModel>(success: true, message: '', data: _banner(bannerId)));
  }

  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) async =>
      Right(BaseResponse<List<CarouselModel>>(success: true, message: '', data: carousels));
}

void main() {
  setUp(() async {
    await GetIt.instance.reset();
    Places.clear();
    AppFeatures.applyFromJson(null);
  });

  group('prepare of the opening screen', () {
    test('after a sign out and in the old banner is not shown and the fetch is waited for', () async {
      final repo = _Repo();
      GetIt.instance.allowReassignment = true;
      BannersModule().registerDependencies(GetIt.instance);
      GetIt.instance.registerLazySingleton<BannerBloc>(() => BannerBloc(getBannerUseCase: GetBannerUseCase(repo)));
      final prepare = openingScreens.visible().firstWhere((s) => s.id == 'banner').prepare;

      await prepare();
      expect(GetIt.instance<BannerBloc>().state.bannerEntity?.id, 1);

      repo.bannerId = 2;
      repo.gate = Completer<void>();
      var finished = false;
      final waiting = prepare().then((_) => finished = true);
      await pumpEventQueue(times: 20);
      expect(finished, isFalse, reason: 'the second launch waits for its own fetch, not for the old state');
      expect(GetIt.instance<BannerBloc>().state.bannerEntity, isNull, reason: 'the old banner is gone while the new one loads');

      repo.gate!.complete();
      await waiting;
      expect(GetIt.instance<BannerBloc>().state.bannerEntity?.id, 2);
    });
  });

  group('a tap on a banner', () {
    final pushed = <RouteSettings>[];

    Future<void> tap(WidgetTester tester, CarouselEntity item) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          key: UniqueKey(),
          onGenerateRoute: (settings) {
            if (settings.name != '/') pushed.add(settings);
            return MaterialPageRoute<void>(settings: settings, builder: (_) => const SizedBox());
          },
          home: Builder(
            builder: (context) => TextButton(onPressed: () => openBanner(context, item), child: const Text('go')),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pump();
    }

    setUp(() {
      pushed.clear();
    });

    testWidgets('a link banner opens its page in the web view, and only an http or https one', (tester) async {
      await tap(tester, const CarouselEntity(id: 2, img: 'a', type: 'link', url: 'https://example.com/x'));
      expect(pushed.single.name, WebViewRoutes.page);
      expect((pushed.single.arguments as Map)['url'], 'https://example.com/x');

      for (final bad in ['javascript:alert(1)', 'intent://x#Intent;end', 'file:///etc/passwd', '']) {
        pushed.clear();
        await tap(tester, CarouselEntity(id: 3, img: 'a', type: 'link', url: bad));
        expect(pushed, isEmpty, reason: bad);
      }
    });

    testWidgets('an event banner opens its page; a link that is not http or https opens nothing', (tester) async {
      await tap(tester, const CarouselEntity(id: 4, img: 'a', type: 'event', url: 'https://example.com/event'));
      expect(pushed.single.name, WebViewRoutes.page);
      expect((pushed.single.arguments as Map)['url'], startsWith('https://example.com/event'));

      for (final bad in ['javascript:alert(1)', 'intent://x#Intent;end', 'file:///etc/passwd']) {
        pushed.clear();
        await tap(tester, CarouselEntity(id: 5, img: 'a', type: 'event', url: bad));
        expect(pushed, isEmpty, reason: bad);
      }
      AppToast.resetForTest();
    });

    testWidgets('a plain banner does nothing', (tester) async {
      await tap(tester, const CarouselEntity(id: 6, img: 'a', type: 'normal', url: 'https://example.com'));

      expect(pushed, isEmpty);
    });
  });

  group('a dead image', () {
    test('is dropped from the list, and comes back with the next list the screen gets', () {
      final dead = DeadImages();
      const a = CarouselEntity(id: 1, img: 'a', type: 'normal');
      const b = CarouselEntity(id: 2, img: 'b', type: 'normal');
      final first = [a, b];

      expect(dead.alive(first), [a, b]);
      expect(dead.add(1), isTrue);
      expect(dead.add(1), isFalse);
      expect(dead.alive(first), [b]);
      expect(dead.alive([a, b]), [a, b], reason: 'a temporary network failure does not hide the banner for ever');
    });
  });

  group('skipping the opening banner', () {
    testWidgets('goes on to the app once, and only when the countdown ran', (tester) async {
      final routes = <String?>[];
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navKey,
        onGenerateRoute: (settings) {
          routes.add(settings.name);
          return MaterialPageRoute<void>(settings: settings, builder: (_) => const SizedBox());
        },
      ));
      routes.clear();
      final bloc = BannerBloc(getBannerUseCase: GetBannerUseCase(_Repo()));

      bloc.add(OnSkipEvent());
      await tester.pump();
      expect(routes, isEmpty, reason: 'a skip with no countdown running goes nowhere');

      bloc.add(StartCountdownEvent());
      await tester.pump();
      bloc.add(OnSkipEvent());
      await tester.pump();
      bloc.add(OnSkipEvent());
      await tester.pump();
      expect(routes, [Routes.layout], reason: 'the second skip finds no timer and does nothing');

    });
  });
}
