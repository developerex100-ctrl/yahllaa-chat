import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/place_value.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/data/model/my_store_model.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';
import 'package:general/src/features/wallet/balance/balance_store.dart';
import 'package:general/src/features/wallet/wallet_balance.dart';
import 'package:general/src/features/wallet/wallet_module.dart';

/// Answers each call by hand.
class _UseCase extends Fake implements MyStoreUseCase {
  final calls = <Completer<Either<NetworkExceptions, MyStoreModel>>>[];

  @override
  ResultFuture<MyStoreModel> call() {
    final c = Completer<Either<NetworkExceptions, MyStoreModel>>();
    calls.add(c);
    return c.future;
  }

  void reply(int i, {int coins = 0, int diamonds = 0, String userUsd = '0', String coupons = '0'}) =>
      calls[i].complete(Right(MyStoreModel(
        id: 1,
        coupons: coupons,
        coins: coins,
        diamonds: diamonds,
        userUsd: double.parse(userUsd),
      )));

  void fail(int i) => calls[i].complete(const Left(UnexpectedError()));
}

class _FakeDio extends Fake implements DioFactory {}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late _UseCase useCase;
  late MyStoreBloc bloc;

  setUp(() {
    Places.clear();
    useCase = _UseCase();
    bloc = MyStoreBloc(getMyStoreUseCase: useCase);
    Places.register(
      walletBalancePlace,
      walletBalanceEntry(() => bloc.store, onChanged: () => bloc.add(const GetMyStoreEvent())),
    );
  });

  tearDown(() async {
    await bloc.close();
    Places.clear();
  });

  test('a refresh fills the state with the server amounts and what the model carries besides', () async {
    final done = Completer<void>();
    bloc.add(GetMyStoreEvent(done: done));
    await _settle();
    useCase.reply(0, coins: 120, diamonds: 7, coupons: '3');
    await done.future;
    final s = bloc.state;
    expect(s.reqState.isLoaded, isTrue);
    expect([s.myStore!.coins, s.myStore!.diamonds, s.myStore!.coupons], [120, 7, '3']);
  });

  test('a failed refresh keeps the last amounts and says it failed', () async {
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.reply(0, coins: 50);
    await _settle();
    final done = Completer<void>();
    bloc.add(GetMyStoreEvent(done: done));
    await _settle();
    useCase.fail(1);
    await done.future;
    expect(bloc.state.myStore!.coins, 50);
    expect(bloc.state.reqState.isError, isTrue);
  });

  test('a local exchange shows at once and a refresh follows on its own', () async {
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.reply(0, coins: 100, diamonds: 40);
    await _settle();
    bloc.add(const EditMyCoinsAndDiamondsLocally(coins: 30, diamonds: 10));
    await _settle();
    expect(bloc.state.myStore!.coins, 130);
    expect(bloc.state.myStore!.diamonds, 30);
    expect(useCase.calls.length, 2, reason: 'the adjustment asked the server again');
    useCase.reply(1, coins: 130, diamonds: 30);
    await _settle();
    expect(bloc.state.myStore!.coins, 130);
  });

  test('a stale reply that started before a local change never shows', () async {
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.reply(0, coins: 100);
    await _settle();
    bloc.add(const GetMyStoreEvent());
    await _settle();
    bloc.add(const EditMyCoinsAndDiamondsLocally(coins: -40, diamonds: 0));
    await _settle();
    useCase.reply(1, coins: 100);
    await _settle();
    expect(bloc.state.myStore!.coins, 60);
  });

  test('a coin movement announced by a feature asks the server again', () async {
    await Places.call(walletBalancePlace, {'op': 'changed'});
    await _settle();
    expect(useCase.calls.length, 1);
  });

  test('the wallet answers the balance place through the bloc store', () async {
    final f = Places.call(walletBalancePlace, {'op': 'refresh'});
    await _settle();
    useCase.reply(0, coins: 9);
    expect((await f)!['coins'], 9);
    final seen = PlaceValue.listenable<Map<String, Object?>>(walletBalancePlace, 'snapshot').value!;
    expect(seen['loaded'], isTrue);
    expect(seen['coins'], 9);
    expect(PlaceValue.listenable<String>(walletBalancePlace, 'coins').value, '9');
  });

  test('a server figure and a local adjustment come through the place the same as through the store', () async {
    final f = Places.call(walletBalancePlace, {'op': 'refresh'});
    await _settle();
    useCase.reply(0, coins: 50, diamonds: 7);
    await f;
    await Places.call(walletBalancePlace, {'op': 'accept', 'coins': '80'});
    expect(bloc.store.snapshot.value.coins, 80);
    await Places.call(walletBalancePlace, {'op': 'adjust', 'coins': -100, 'diamonds': -3});
    expect(bloc.store.snapshot.value.coins, 0, reason: 'the floor is zero');
    expect(bloc.store.snapshot.value.diamonds, 4);
    await Places.call(walletBalancePlace, {'op': 'reset'});
    expect(bloc.store.snapshot.value, BalanceSnapshot.unknown);
  });

  test('without the wallet the place is empty: nothing is known and nobody answers', () async {
    Places.clear();
    expect(PlaceValue.listenable<Map<String, Object?>>(walletBalancePlace, 'snapshot').value, isNull);
    expect(PlaceValue.listenable<String>(walletBalancePlace, 'coins').value, isNull);
    expect(await Places.call(walletBalancePlace, {'op': 'refresh'}), isNull);
  });

  test('after the store is reset (logout or switch) the state forgets the old account', () async {
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.reply(0, coins: 500, diamonds: 9);
    await _settle();
    expect(bloc.state.myStore!.coins, 500);
    bloc.store.reset();
    await _settle();
    await _settle();
    expect(bloc.state.myStore, isNull);
    expect(bloc.state.reqState.isLoaded, isFalse);
  });

  test('a value that is there and is not a number fails the read instead of becoming a confirmed zero', () async {
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.calls[0].complete(const Right(MyStoreModel(id: 1, coins: 'abc', diamonds: 9)));
    await _settle();
    await _settle();
    expect(bloc.store.snapshot.value.loaded, isFalse);
    expect(bloc.state.myStore, isNull);
    expect(bloc.state.reqState.isError, isTrue);
  });

  test('a later good reply after a bad one loads normally', () async {
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.reply(0, coins: 70);
    await _settle();
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.calls[1].complete(const Right(MyStoreModel(id: 1, coins: 'abc')));
    await _settle();
    await _settle();
    expect(bloc.state.myStore!.coins, 70, reason: 'the last good amounts stay');
    bloc.add(const GetMyStoreEvent());
    await _settle();
    useCase.reply(2, coins: 75);
    await _settle();
    expect(bloc.state.myStore!.coins, 75);
  });

  test('after the container is reset (logout or switch) the place answers unknown and a coin movement does nothing', () async {
    Places.clear();
    final di = GetIt.asNewInstance();
    di.registerSingleton<DioFactory>(_FakeDio());
    WalletModule().registerDependencies(di);
    di<MyStoreBloc>();
    expect(Places.entries(walletBalancePlace), hasLength(1));
    await di.reset();
    expect(await Places.call(walletBalancePlace, {'op': 'changed'}), {
      'coins': 0, 'diamonds': 0, 'userUsd': 0.0, 'agentUsd': 0.0, 'walletBalance': 0.0, 'loaded': false, 'error': false,
    });
    expect(PlaceValue.listenable<Map<String, Object?>>(walletBalancePlace, 'snapshot').value!['loaded'], isFalse);
  });
}
