// Mine reads the balance from MyStoreBloc, but a room gift only moved
// the room sheet's own number (RoomData.myCoins, fed by the gift frame). Mine
// kept the pre-send balance. Two things have to hold: a confirmed send asks
// MyStoreBloc for the real balance, and pull-to-refresh waits for that fetch.
import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/wallet/data/model/my_store_model.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';

class _ServerBalance implements MyStoreUseCase {
  _ServerBalance(this.coins);
  int coins;
  int calls = 0;
  final gate = Completer<void>();

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);

  @override
  get baseRepositoryProfile => throw UnimplementedError();

  @override
  Future<Either<NetworkExceptions, MyStoreModel>> call() async {
    calls++;
    await gate.future;
    return Right(MyStoreModel(coins: coins));
  }
}

void main() {
  burstTests();
  test(
    'GetMyStoreEvent.done completes only after the new balance is emitted',
    () async {
      final server = _ServerBalance(304090);
      final bloc = MyStoreBloc(getMyStoreUseCase: server);

      server.gate.complete();
      bloc.add(const GetMyStoreEvent());
      await bloc.stream.firstWhere((s) => s.myStore != null);
      expect(bloc.state.myStore?.coins, 304090);

      // A gift is sent: the server is now at 304040, the bloc still says 304090.
      server.coins = 304040;
      final done = Completer<void>();
      bloc.add(GetMyStoreEvent(done: done));
      await done.future;

      expect(bloc.state.myStore?.coins, 304040);
      expect(server.calls, 2);
      await bloc.close();
    },
  );

  test(
    'a failed fetch still completes done (the spinner must not hang)',
    () async {
      final bloc = MyStoreBloc(getMyStoreUseCase: _Failing());
      final done = Completer<void>();
      bloc.add(GetMyStoreEvent(done: done));
      await done.future.timeout(const Duration(seconds: 5));
      await bloc.close();
    },
  );
}

class _Failing implements MyStoreUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);

  @override
  get baseRepositoryProfile => throw UnimplementedError();

  @override
  Future<Either<NetworkExceptions, MyStoreModel>> call() async =>
      const Left(UnexpectedError());
}

class _Scripted implements MyStoreUseCase {
  final replies = <Completer<int>>[];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);

  @override
  get baseRepositoryProfile => throw UnimplementedError();

  @override
  Future<Either<NetworkExceptions, MyStoreModel>> call() async {
    final c = Completer<int>();
    replies.add(c);
    return Right(MyStoreModel(coins: await c.future));
  }
}

void burstTests() {
  test(
    '5 back-to-back events cost at most 2 requests, last reply wins, all done complete',
    () async {
      final server = _Scripted();
      final bloc = MyStoreBloc(getMyStoreUseCase: server);
      final dones = List.generate(5, (_) => Completer<void>());

      for (final d in dones) {
        bloc.add(GetMyStoreEvent(done: d));
        await Future<void>.delayed(Duration.zero);
      }
      expect(
        server.replies.length,
        1,
        reason: 'one in flight, the rest coalesced',
      );

      server.replies[0].complete(304090); // reply that predates the later gifts
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(server.replies.length, 2);
      expect(
        dones.where((d) => d.isCompleted).length,
        1,
        reason: 'coalesced waiters wait for the fresher fetch',
      );

      server.replies[1].complete(304040);
      await Future.wait(
        dones.map((d) => d.future),
      ).timeout(const Duration(seconds: 5));

      expect(server.replies.length, 2);
      expect(bloc.state.myStore?.coins, 304040);
      await bloc.close();
    },
  );
}
