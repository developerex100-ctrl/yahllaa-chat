// What a tap on a banner may open, and how the opening banner behaves when its fetch fails or its screen is built twice.

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/data/model/carousel_model.dart';
import 'package:general/src/features/banners/domain/base_repo/banners_base_repository.dart';
import 'package:general/src/features/banners/domain/use_case/get_banner_usecase.dart';
import 'package:general/src/features/banners/banners_params.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_bloc.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_event.dart';
import 'package:general/src/features/banners/presentation/carousel/open_banner_link.dart';

const _banner = BannerModel(
  id: 7,
  title: 't',
  buttonText: '',
  imageUrl: 'banners/a.png',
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
  bool fail = false;

  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() async {
    if (fail) return const Left(NoInternetConnection());
    return const Right(BaseResponse<BannerModel>(success: true, message: '', data: _banner));
  }

  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) => throw UnimplementedError();
}

void main() {
  group('a banner link is http or https with a host', () {
    const cases = <String, String?>{
      'https://example.com/promo?a=1': 'https://example.com/promo?a=1',
      '  http://example.com ': 'http://example.com',
      'javascript:alert(1)': null,
      'intent://scan/#Intent;scheme=zxing;end': null,
      'file:///etc/passwd': null,
      'data:text/html;base64,PHNjcmlwdD4=': null,
      '//evil.example': null,
      'https://': null,
      '': null,
    };
    cases.forEach((stored, opened) {
      test('"$stored"', () => expect(safeBannerUri(stored)?.toString(), opened));
    });
    test('no link at all', () => expect(safeBannerUri(null), isNull));
  });

  test('a chat link is told by its host, not by a word anywhere in the url', () {
    expect(isBannerChatLink(Uri.parse('https://wa.me/201000000000')), isTrue);
    expect(isBannerChatLink(Uri.parse('https://chat.whatsapp.com/abc')), isTrue);
    expect(isBannerChatLink(Uri.parse('https://evil.example/?next=wa.me')), isFalse);
    expect(isBannerChatLink(Uri.parse('https://notwhatsapp.com/x')), isFalse);
  });

  test('a banner from the last launch is gone when this launch\'s fetch fails', () async {
    final repo = _Repo();
    final bloc = BannerBloc(getBannerUseCase: GetBannerUseCase(repo));

    bloc.add(const GetBannerEvent());
    await bloc.stream.firstWhere((s) => s.requestState.isLoaded);
    expect(bloc.state.bannerEntity, isNotNull);

    repo.fail = true;
    bloc.add(const GetBannerEvent());
    await pumpEventQueue(times: 50);
    expect(bloc.state.requestState.isLoaded, isFalse);
    expect(bloc.state.bannerEntity, isNull);
    await bloc.close();
  });

  test('starting the countdown twice leaves one timer', () {
    fakeAsync((async) {
      final bloc = _CountingBloc(GetBannerUseCase(_Repo()));
      bloc.add(StartCountdownEvent());
      async.flushMicrotasks();
      bloc.add(StartCountdownEvent());
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 3));
      async.flushMicrotasks();

      expect(bloc.ticks, 3, reason: 'one tick a second, whatever the number of times the screen was built');
      expect(bloc.state.countdown, 2);
      bloc.close();
    });
  });
}

class _CountingBloc extends BannerBloc {
  _CountingBloc(GetBannerUseCase useCase) : super(getBannerUseCase: useCase);

  int ticks = 0;

  @override
  void onEvent(BaseGetBannerEvents event) {
    if (event is UpdateCountdownEvent) ticks++;
    super.onEvent(event);
  }
}
