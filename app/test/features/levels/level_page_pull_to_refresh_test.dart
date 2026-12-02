import 'dart:async';
import 'dart:io';
import 'package:dartz/dartz.dart' show Left, Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_state.dart';
import 'package:general/src/features/levels/data/levels_badges_model.dart';
import 'package:general/src/features/levels/data/user_levels_model.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/view/level_page.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

/// A use case whose answers are held until the test lets them go (nothing is asked of a network).
class _Gate<T> {
  final calls = <Completer<void>>[];
  bool open = true;

  Future<void> hold() {
    if (open) return Future<void>.value();
    final c = Completer<void>();
    calls.add(c);
    return c.future;
  }

  void release() {
    for (final c in calls) {
      c.complete();
    }
    calls.clear();
  }
}

class _Badges implements LevelsBadgesUc {
  final gate = _Gate<BadgesModel>();
  bool fails = false;

  @override
  ResultFuture<BaseResponse<BadgesModel>> call() async {
    await gate.hold();
    if (fails) return const Left(NetworkExceptions());
    return const Right(BaseResponse(success: true, message: '', data: BadgesModel()));
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _User implements UserLevelsUc {
  final gate = _Gate<UserLevelsModel>();
  bool fails = false;

  @override
  ResultFuture<BaseResponse<UserLevelsModel>> call() async {
    await gate.hold();
    if (fails) return const Left(NetworkExceptions());
    return const Right(BaseResponse(success: true, message: '', data: UserLevelsModel()));
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Bloc extends LevelBloc {
  _Bloc(this.badges, this.user) : super(levelsBadgesUc: badges, userLevelUc: user);

  final _Badges badges;
  final _User user;

  void show(AllLevelsState s) => emit(s);
}

/// The default «refresh» button of the empty panel is gone (owner, 2026-11-08): a pull down on the empty or the failed levels page is the only way to load it
/// again, and the spinner of that pull must last exactly as long as the load (the bloc says nothing while it reloads, so the page watches it itself).
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('levels_pull').path));
  tearDown(() async => GetIt.instance.reset());

  for (final state in [RequestState.empty, RequestState.error, RequestState.offline]) {
    testWidgets('the ${state.name} levels page: the pull lasts until BOTH requests are answered', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 760);
      addTearDown(t.view.reset);
      final bloc = _Bloc(_Badges(), _User());
      GetIt.instance.registerSingleton<LevelBloc>(bloc);
      await t.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => const MaterialApp(home: LevelPage()),
      ));
      await t.pump(const Duration(milliseconds: 300));
      bloc.show(AllLevelsState(levelsBadgesRequest: state));
      await t.pump();

      // from here on the answers are held back
      bloc.badges.gate.open = false;
      bloc.user.gate.open = false;
      final pull = t.widget<RefreshIndicatorWidget>(find.byType(RefreshIndicatorWidget)).onRefresh();
      var done = false;
      unawaited(pull.then((_) => done = true));

      await t.pump(const Duration(milliseconds: 50));
      expect(bloc.badges.gate.calls, hasLength(1), reason: 'the badges are asked for again');
      expect(bloc.user.gate.calls, hasLength(1), reason: 'the user levels are asked for again');
      expect(done, isFalse, reason: 'it finished before any answer came');

      bloc.badges.gate.release();
      await t.pump(const Duration(milliseconds: 50));
      expect(done, isFalse, reason: 'it finished with the user levels still on their way');

      bloc.user.gate.release();
      await t.pump(const Duration(milliseconds: 50));
      expect(done, isTrue);
    });
  }

  testWidgets('a request that FAILS still ends the pull and clears the busy flag', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 760);
    addTearDown(t.view.reset);
    final bloc = _Bloc(_Badges(), _User());
    GetIt.instance.registerSingleton<LevelBloc>(bloc);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: LevelPage()),
    ));
    await t.pump(const Duration(milliseconds: 300));
    bloc.show(const AllLevelsState(levelsBadgesRequest: RequestState.empty));
    await t.pump();

    bloc.badges.fails = true;
    bloc.user.fails = true;
    final pull = t.widget<RefreshIndicatorWidget>(find.byType(RefreshIndicatorWidget)).onRefresh();
    var done = false;
    unawaited(pull.then((_) => done = true));
    await t.pump(const Duration(milliseconds: 50));

    expect(done, isTrue, reason: 'the pull never ended after the requests failed');
    expect(bloc.state.levelsBadgesBusy, isFalse, reason: 'the badges flag stayed up after a failure');
    expect(bloc.state.userLevelsBusy, isFalse, reason: 'the user levels flag stayed up after a failure');
    expect(bloc.state.levelsBadgesRequest, RequestState.error);
    expect(bloc.state.userLevelsRequest, RequestState.error);
  });
}
