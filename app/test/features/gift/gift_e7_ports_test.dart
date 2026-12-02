import 'support/strip_queue.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/core/base/places.dart';
import 'support/gift_lucky_seats_support.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/lucky_gift/presentation/controller/lucky_gift_controller.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/lucky_gift/domain/use_case/send_lucky_gift_uc.dart';
import 'package:general/src/features/gift/data/gift_remote_data_source.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';
import 'package:general/src/features/gift/gift_module.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_session.dart';
import 'package:general/src/features/gift/presentation/gift_session_place.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';
import 'package:general/src/features/gift/presentation/messages/gift_chat_line_view.dart';

/// What the gifts give the E7p base ports (app E7): the bag refresh that waits,
/// the banner line, and the room's gift total.
class _BagUc implements FetchGiftsUC {
  final gate = Completer<void>();
  final asked = <int>[];

  @override
  ResultFuture<BaseResponse<List<GiftsModel>>> call(int params) async {
    asked.add(params);
    await gate.future;
    return const Right(BaseResponse(success: true, message: '', data: []));
  }
}

class _FailUc implements FetchGiftsUC {
  @override
  ResultFuture<BaseResponse<List<GiftsModel>>> call(int params) async =>
      const Left(NetworkExceptions());
}

class _HostSeats implements FakeSeats {
  _HostSeats(this.host, this.bar);
  final GlobalKey? host;
  final GlobalKey? bar;
  @override
  GlobalKey? get hostAvatarKey => host;
  @override
  GlobalKey? get visitorsBarKey => bar;
  @override
  GlobalKey? avatarKey(String userId) => null;
  @override
  List<({int index, String occupant})> occupiedSeats() => const [];
  @override
  ({List<List<int>> rows, double seatSize})? gridFor(double w) => null;
}

class _NoTransport implements GiftTransport {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _NoCategoryUc implements FetchGiftCategoryUC {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUp(() {
    final di = GetIt.instance;
    di.allowReassignment = true;
  });
  tearDown(() async {
    StripQueue.clear();
    Places.clear();
    await GetIt.instance.reset();
  });

  test('refreshBag returns only after the bag answer is in', () async {
    final uc = _BagUc();
    final bloc = FetchGiftBloc(uc, _NoCategoryUc());
    GetIt.instance.registerSingleton<FetchGiftBloc>(bloc);

    var finished = false;
    final f = const GiftSurfaceImpl().refreshBag().then((_) => finished = true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(uc.asked, [-1], reason: 'the bag is gifts type -1');
    expect(finished, isFalse, reason: 'the answer is not in yet');

    uc.gate.complete();
    await f.timeout(const Duration(seconds: 3));
    expect(bloc.state.bagReqState, RequestState.loaded);
    await bloc.close();
  });

  test('refreshBag also returns when the bag request fails', () async {
    final bloc = FetchGiftBloc(_FailUc(), _NoCategoryUc());
    GetIt.instance.registerSingleton<FetchGiftBloc>(bloc);

    await const GiftSurfaceImpl().refreshBag().timeout(const Duration(seconds: 3));

    expect(bloc.state.bagReqState, isNot(RequestState.loaded));
    await bloc.close();
  });

  test('the module provides the banner line and its dismiss', () {
    GiftModule().registerDependencies(GetIt.asNewInstance());
    final di = GetIt.instance;
    di.registerSingleton<ShowBannersBloc>(ShowBannersBloc());
    final c = GiftController();
    c.userBannerData.clear();

    expect(StripQueue.available, isTrue);
    StripQueue.enqueue({'coins': '5', 'seq_probe': 1}, 'game');
    expect(c.userBannerData.single['bannerType'], 'game');

    StripQueue.dismissCurrent();
    expect(c.userBannerData, isEmpty, reason: 'the head is dropped');
    c.resetBannerQueue();
  });

  test('the module provides the gift total as a raw number', () async {
    GiftModule().registerDependencies(GetIt.asNewInstance());
    final bloc = GiftBloc();
    GetIt.instance.registerSingleton<GiftBloc>(bloc);

    expect(Places.entry('gift.session', 'gift'), isNotNull);
    final stat = Places.entry('gift.session', 'gift')!.get<GiftTotalStat>('totalStat')!;
    expect(stat.following, isFalse, reason: 'nobody listens yet');
    var ticks = 0;
    void onTick() => ticks++;
    stat.addListener(onTick);
    expect(stat.following, isTrue);

    bloc.add(const UpdatePlaceGiftsPriceEvent(price: '12345'));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(stat.value, '12345', reason: 'raw, not abbreviated');
    expect(ticks, 1);
    stat.removeListener(onTick);
    expect(stat.following, isFalse, reason: 'the last listener left');
    bloc.add(const UpdatePlaceGiftsPriceEvent(price: '9'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(ticks, 1, reason: 'nobody listens, nothing follows the bloc');
    await bloc.close();
  });

  test('starting the session sets the gift total from the price handed over', () async {
    final bloc = GiftBloc();
    GetIt.instance.registerSingleton<GiftBloc>(bloc);

    (giftSessionEntry.data['start'] as void Function(Object?))('350');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state.price, '350');

    (giftSessionEntry.data['start'] as void Function(Object?))(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state.price, '350', reason: 'no price handed over, no change');
    await bloc.close();
  });

  test('a target without a user id opens the box with a recipient picker', () {
    const surface = GiftSurfaceImpl();
    final pick = surface.buildSheet(
      target: const {'userId': '', 'userName': 'x', 'userImage': 'y'},
      transport: _NoTransport(),
    );
    expect(pick.isSingleUser, isFalse);
    expect(pick.userId, isNull);
    expect(pick.userName, isNull);

    final one = surface.buildSheet(
      target: const {'userId': '7', 'userName': 'x'},
      transport: _NoTransport(),
    );
    expect(one.isSingleUser, isTrue);
    expect(one.userId, '7');
  });

  testWidgets('the live host avatar comes from the seat map port', (t) async {
    final host = GlobalKey();
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 800),
        builder:
            (_, __) => MaterialApp(
              home: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(key: host, width: 40, height: 40),
              ),
            ),
      ),
    );
    fillLuckySeats(_HostSeats(host, GlobalKey()));
    addTearDown(Places.clear);

    final r = LuckyGiftController.instance.resolveSeat(
      'nobody',
      seatIndex: -1,
      slot: 0,
      totalSlots: 1,
    );

    expect(r.source, SeatResolveSource.liveHostAvatar);
  });

  test('the gift chat line takes gift announcements and leaves other text', () {
    Places.clear();
    addTearDown(Places.clear);
    GiftModule().registerDependencies(GetIt.asNewInstance());
    final line = Places.entry('gift.session', 'gift')!.get<Widget? Function(String, double)>('chatLine')!;

    expect(line('3 x ارسل هدية قيمتها 90 الى Sara', 12), isA<GiftChatLineView>());
    expect(line('1 x ارسل هدية حظ قيمتها 5 الى Ali', 12), isA<GiftChatLineView>());
    expect(line('مساء الخير', 12), isNull, reason: 'an ordinary comment stays an ordinary comment');
    expect(line('', 12), isNull);
  });

  test('a gift line that does not parse is shown as it arrived', () {
    const odd = 'ارسل هدية قيمتها غير مفهومة';
    expect(GiftChatLineView.localized(odd), odd);
    expect(GiftChatLineView.localized('مساء الخير'), isNull);
    expect(GiftChatLineView.localized('3 x ارسل هدية قيمتها 90 الى Sara'), isNot(contains('ارسل هدية')));
  });

  testWidgets('the live visitors bar comes from the seat map port', (t) async {
    final bar = GlobalKey();
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 800),
        builder:
            (_, __) => MaterialApp(
              home: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(key: bar, width: 40, height: 40),
              ),
            ),
      ),
    );
    fillLuckySeats(_HostSeats(null, bar));
    addTearDown(Places.clear);

    final r = LuckyGiftController.instance.resolveSeat(
      'nobody',
      seatIndex: -1,
      slot: 0,
      totalSlots: 1,
    );

    expect(r.source, SeatResolveSource.liveVisitorsBar);
  });

  test('the module registers the gift calls and their use cases', () {
    final di = GetIt.asNewInstance();

    GiftModule().registerDependencies(di);

    expect(di.isRegistered<GiftRemoteDataSource>(), isTrue);
    expect(di.isRegistered<GiftRepository>(), isTrue);
    expect(di.isRegistered<FetchGiftCategoryUC>(), isTrue);
    expect(di.isRegistered<FetchGiftsUC>(), isTrue);
    expect(di.isRegistered<SendGiftUC>(), isTrue);
    // the lucky send is the lucky gifts add-on's, not the gift module's
    expect(di.isRegistered<SendLuckyGiftUC>(), isFalse);
  });
}
