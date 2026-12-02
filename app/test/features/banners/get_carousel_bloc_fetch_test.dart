// The carousel bloc fetches every strip through one routine. What a strip owns in the state, and that a burst of events for one place
// (a pull-to-refresh asks for it together with the rest) fetches it once, must hold.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/data/model/carousel_model.dart';
import 'package:general/src/features/banners/domain/base_repo/banners_base_repository.dart';
import 'package:general/src/features/banners/domain/use_case/get_carousel_uc.dart';
import 'package:general/src/features/banners/presentation/carousel/bloc/get_carousel_bloc.dart';
import 'package:general/src/features/banners/banners_params.dart';

class _FakeRepo implements BannersBaseRepository {
  final List<StripParams> asked = [];

  /// While set, an answer waits for it: two events sent together are then really in flight together.
  Completer<void>? gate;
  NetworkExceptions? failWith;
  List<CarouselModel> answer = const [CarouselModel(id: 1, img: 'a.png', type: 'normal')];

  @override
  ResultFuture<BaseResponse<List<CarouselModel>>> getCarousel(StripParams param) async {
    asked.add(param);
    await (gate?.future ?? Future<void>.value());
    final error = failWith;
    if (error != null) return Left(error);
    return Right(BaseResponse<List<CarouselModel>>(success: true, message: '', data: answer));
  }

  @override
  ResultFuture<BaseResponse<BannerModel>> getBanner() => throw UnimplementedError();
}

void main() {
  late _FakeRepo repo;
  late GetCarouselBloc bloc;

  setUp(() {
    repo = _FakeRepo();
    bloc = GetCarouselBloc(getCarouselUc: GetCarouselUc(repo));
  });

  tearDown(() => bloc.close());

  Future<void> settle() => pumpEventQueue(times: 200);

  test('every place asks the server for its own name and fills only its own strip', () async {
    bloc
      ..add(const GetStripEvent('first_list'))
      ..add(const GetStripEvent('second_list'));
    await settle();

    expect(repo.asked.map((p) => p.place).toSet(), {'first_list', 'second_list'});
    final s = bloc.state;
    expect(s.strip('first_list').items, hasLength(1));
    expect(s.strip('second_list').items, hasLength(1));
    expect([s.strip('first_list').state, s.strip('second_list').state], everyElement(RequestState.loaded));
    expect(s.strip('another_list'), const StripState(), reason: 'a place nobody asked for is idle and empty');
  });

  test('a place that answers nothing is empty, one that fails is an error, one that is offline is offline', () async {
    repo.answer = const [];
    bloc.add(const GetStripEvent('first_list'));
    await settle();
    expect(bloc.state.strip('first_list').state, RequestState.empty);

    repo.failWith = const NetworkExceptions();
    bloc.add(const GetStripEvent('second_list'));
    await settle();
    expect(bloc.state.strip('second_list').state, RequestState.error);

    repo.failWith = const NoInternetConnection();
    bloc.add(const GetStripEvent('third_list'));
    await settle();
    expect(bloc.state.strip('third_list').state, RequestState.offline);
  });

  test('loading is shown first only when the event asks for it', () async {
    final seen = <RequestState>[];
    final sub = bloc.stream.listen((s) => seen.add(s.strip('first_list').state));
    bloc.add(const GetStripEvent('first_list', isLoading: false));
    await settle();
    expect(seen, [RequestState.loaded]);

    seen.clear();
    bloc.add(const GetStripEvent('second_list'));
    await settle();
    expect(seen, [RequestState.loaded, RequestState.loaded], reason: 'loading the second strip leaves the first as it was');

    final own = <RequestState>[];
    final ownSub = bloc.stream.listen((s) => own.add(s.strip('third_list').state));
    bloc.add(const GetStripEvent('third_list'));
    await settle();
    await sub.cancel();
    await ownSub.cancel();
    expect(own, [RequestState.loading, RequestState.loaded]);
  });

  test('a burst of events for one place fetches it once, and another place is fetched on its own', () async {
    repo.gate = Completer<void>();
    bloc
      ..add(const GetStripEvent('first_list'))
      ..add(const GetStripEvent('first_list'))
      ..add(const GetStripEvent('second_list'));
    await settle();
    expect(repo.asked.where((p) => p.place == 'first_list'), hasLength(1), reason: 'the second one found the first in flight');
    expect(repo.asked.where((p) => p.place == 'second_list'), hasLength(1));
    repo.gate!.complete();
    await settle();

    bloc.add(const GetStripEvent('first_list'));
    await settle();
    expect(repo.asked.where((p) => p.place == 'first_list'), hasLength(1), reason: 'in flight, then just fetched');
  });

  test('a failed fetch is not remembered as a success: it is asked again', () async {
    repo.failWith = const NetworkExceptions();
    bloc.add(const GetStripEvent('first_list'));
    await settle();
    repo.failWith = null;
    bloc.add(const GetStripEvent('first_list'));
    await settle();

    expect(repo.asked.where((p) => p.place == 'first_list'), hasLength(2));
    expect(bloc.state.strip('first_list').state, RequestState.loaded);
  });

  test('the page of a slider is kept per place', () async {
    bloc
      ..add(const ChangeStripPage(place: 'first_list', index: 2))
      ..add(const ChangeStripPage(place: 'second_list', index: 1));
    await settle();

    expect([bloc.state.pageOf('first_list'), bloc.state.pageOf('second_list'), bloc.state.pageOf('third_list')], [2, 1, 0]);
  });
}
