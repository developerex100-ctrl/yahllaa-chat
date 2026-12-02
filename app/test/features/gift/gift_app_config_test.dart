import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_hooks.dart';
import 'package:get_it/get_it.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/gift/gift_module.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_events.dart';

class _GiftSpy extends Fake implements FetchGiftBloc {
  final events = <Object>[];
  @override
  void add(event) => events.add(event);
}

class _StoreSpy extends Fake implements CacheStore {
  final dropped = <RegExp>[];
  @override
  Future<void> deleteFromPath(RegExp pathPattern, {Map<String, String?>? queryParams}) async =>
      dropped.add(pathPattern);
}


/// The module reacts to the base's app-check signal (split out of core/app_hooks_test).
void main() {
  final di = GetIt.instance;

  tearDown(() async => di.reset());

  test('the gift catalog refetches its categories on its signal', () async {
    final gifts = _GiftSpy();
    di.registerSingleton<FetchGiftBloc>(gifts);
    await GiftModule().onAppConfig(const AppConfigSnapshot());
    expect(gifts.events, isEmpty);
    await GiftModule().onAppConfig(const AppConfigSnapshot(refresh: {'gifts'}));
    expect(gifts.events.single, isA<FetchGiftCategoryEvent>());
  });

  test('the gift signal also drops the 30-minute HTTP cache of the catalog', () async {
    final store = _StoreSpy();
    DioFactory.cacheStore = store;
    di.registerSingleton<FetchGiftBloc>(_GiftSpy());
    await GiftModule().onAppConfig(const AppConfigSnapshot());
    expect(store.dropped, isEmpty);
    await GiftModule().onAppConfig(const AppConfigSnapshot(refresh: {'gifts'}));
    expect(store.dropped.single.hasMatch('/api/v1/gifts/v2?type=1'), isTrue);
  });
}
