// The default "Refresh" button of the empty state is gone, so an empty bag tab reloads by pulling down. The pull must ask the server for the tab again.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_bag_pull');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async => Hive.close());

  testWidgets('pulling down on an empty bag tab loads it again', (t) async {
    await di.reset();
    final repo = _Repo();
    di.registerLazySingleton(() => MyBagBloc(getBackPackUseCase: GetBackBagUseCase(repository: repo)));
    di.registerLazySingleton<UseUnUseBloc>(() => UseUnUseBloc(unUseBagItemUseCase: UnUseBagItemUseCase(repository: repo), useBagItemUseCase: UseBagItemUseCase(repository: repo)));
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);

    await t.pumpWidget(ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => const MaterialApp(home: BagPage())));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    final before = repo.calls;
    expect(before, greaterThan(0), reason: 'the first tab was loaded');
    expect(find.byType(RefreshIndicatorWidget), findsWidgets, reason: 'the empty tab can be pulled');

    await t.fling(find.byType(RefreshIndicatorWidget).first, const Offset(0, 400), 1000);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(seconds: 1));
    expect(repo.calls, greaterThan(before), reason: 'the pull asked the server again');
    await t.pumpAndSettle(const Duration(seconds: 1));
  });
}

class _Repo implements BaseBagRepository {
  int calls = 0;

  @override
  ResultFuture<BaseResponse<List<MyBagModel>>> fetchMyBag({required String type}) async {
    calls++;
    return Right(BaseResponse<List<MyBagModel>>(success: true, message: '', data: const []));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}
