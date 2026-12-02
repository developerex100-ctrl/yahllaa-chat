import 'package:general/src/core/base/places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/gift/presentation/bloc/banners_bloc/banners_bloc.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/domain/gift_self_heal.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/gift_session.dart';
import 'package:general/src/features/gift/presentation/gift_session_place.dart';

void main() {
  setUpAll(() {
    final di = GetIt.instance;
    if (!di.isRegistered<GiftBloc>()) di.registerLazySingleton(() => GiftBloc());
    if (!di.isRegistered<AlphaGiftManagerBloc>()) di.registerLazySingleton(() => AlphaGiftManagerBloc());
    if (!di.isRegistered<ShowBannersBloc>()) di.registerLazySingleton<ShowBannersBloc>(() => ShowBannersBloc());
    if (!di.isRegistered<GiftSendBloc>()) di.registerLazySingleton(() => GiftSendBloc());
    if (!di.isRegistered<FetchGiftBloc>()) di.registerLazySingleton<FetchGiftBloc>(() => throw StateError('never built here'));
  });

  test('the gift total is one number everywhere: unknown is 0, text and numbers read the same', () {
    expect(giftTotalText(null), giftTotalText('0'));
    expect(giftTotalText(''), giftTotalText(0));
    expect(giftTotalText('null'), giftTotalText(0));
    expect(giftTotalText('1500'), giftTotalText(1500));
    expect(giftTotalText('1500.0'), giftTotalText(1500.0));
    expect(giftTotalText('abc'), giftTotalText(0));
    expect(giftTotalText(1500), isNot(giftTotalText(0)));
  });

  test('leaving the session clears the queued gifts and the self-heal memory', () {
    GiftController().normalGiftsToShow.add({'id': 1});
    final heal = GiftSelfHeal.instance;
    expect(heal.claim('f1'), isTrue);
    expect(heal.claim('f1'), isFalse);
    expect(giftSessionEntry.data['leave'], isNotNull);
    expect(giftSessionEntry.data['tearDown'], isNotNull);

    // reset() lives behind both the exit and the teardown hooks
    giftSessionEntry.get<void Function()>('leave')!();
    expect(GiftController().normalGiftsToShow, isEmpty);
    expect(heal.claim('f1'), isTrue, reason: 'a new session starts with no spent frames');
    expect(heal.claim('f1'), isFalse);

    GiftController().normalGiftsToShow.add({'id': 2});
    (giftSessionEntry.data['tearDown'] as Function)();
    expect(GiftController().normalGiftsToShow, isEmpty);
    expect(heal.claim('f1'), isTrue);
    expect(identical(GiftSelfHeal.instance, heal), isTrue);
  });

  test('leaving the session also hides the gift video ', () async {
    final bloc = GetIt.instance<GiftBloc>();
    bloc.add(const SetVideoVisibilityEvent(isVisible: true));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.isVisible, isTrue);

    giftSessionEntry.get<void Function()>('leave')!();
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.isVisible, isFalse);
  });

  test('tearing the session down forgets the gift sheet and the per-session blocs start fresh', () {
    GiftController().userIntroData['user_name_intro'] = 'someone';
    GiftController().userBannerData.add({'seq': 1});
    final di = GetIt.instance;
    final sendBefore = di<GiftSendBloc>();

    (giftSessionEntry.data['tearDown'] as Function)();

    expect(GiftController().userIntroData['user_name_intro'], '');
    expect(GiftController().userBannerData, isEmpty);
    expect(identical(di<GiftSendBloc>(), sendBefore), isFalse);
  });

  test('the gift session carries no lucky hook: the network end of the lucky session belongs to the add-on', () {
    expect(giftSessionEntry.data['endSession'], isNull);
  });
}
