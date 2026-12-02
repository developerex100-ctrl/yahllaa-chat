// ignore_for_file: prefer_const_constructors
// After "Un use" / "Use" in the VIP centre the bag kept marking the old
// bubble as worn (the server and the chat were right). The bag caches each tab;
// the VIP centre now publishes WearChanged and the bag re-reads its loaded tabs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/wear_changed.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  test('a loaded tab is re-read when what is worn changes elsewhere', () async {
    final repo = _FakeBagRepository({
      '5': [_bag(1, worn: true), _bag(2)],
    });
    final bloc = MyBagBloc(
        getBackPackUseCase: GetBackBagUseCase(repository: repo));
    bloc.add(loadBagEventFor(StoreTab.bubble, isLoading: true));
    await _settle();
    expect(bloc.state.selectedFor(StoreTab.bubble)?.id, 1);

    // The VIP centre puts bubble 2 on and takes 1 off, server side.
    repo.byType['5'] = [_bag(1), _bag(2, worn: true)];
    WearChanged.notifyChanged();
    await _settle();

    expect(repo.requested, ['5', '5'], reason: 'the bubble tab was reloaded');
    expect(bloc.state.selectedFor(StoreTab.bubble)?.id, 2);
    await bloc.close();
  });

  test('tabs nobody opened are not fetched', () async {
    final repo = _FakeBagRepository({'5': [_bag(1)]});
    final bloc = MyBagBloc(
        getBackPackUseCase: GetBackBagUseCase(repository: repo));
    bloc.add(loadBagEventFor(StoreTab.bubble));
    await _settle();

    WearChanged.notifyChanged();
    await _settle();

    expect(repo.requested.toSet(), {'5'});
    await bloc.close();
  });

  test('a closed bag stops listening', () async {
    final repo = _FakeBagRepository({'5': [_bag(1)]});
    final bloc = MyBagBloc(
        getBackPackUseCase: GetBackBagUseCase(repository: repo));
    bloc.add(loadBagEventFor(StoreTab.bubble));
    await _settle();
    await bloc.close();

    WearChanged.notifyChanged();
    await _settle();

    expect(repo.requested, ['5']);
  });

  test('a bag the container threw away (account switch) stops reloading',
      () async {
    final repo = _FakeBagRepository({'5': [_bag(1)]});
    final di = GetIt.asNewInstance();
    // Registered the way mall_bag_module.dart registers it.
    di.registerLazySingleton(
        () => MyBagBloc(
            getBackPackUseCase:
                GetBackBagUseCase(repository: repo)),
        dispose: (bloc) => bloc.close());
    di<MyBagBloc>().add(loadBagEventFor(StoreTab.bubble));
    await _settle();
    expect(repo.requested, ['5']);

    await di.reset();
    WearChanged.notifyChanged();
    await _settle();

    expect(repo.requested, ['5'], reason: 'the old bag must not reload');
  });

  test('the module registers the bag with a dispose', () {
    final src = File('lib/src/features/mall/mall_module.dart')
        .readAsStringSync();
    final reg = src.substring(src.indexOf('registerLazySingleton(() => MyBagBloc('));
    expect(reg.substring(0, reg.indexOf(';')), contains('dispose:'));
  });

  test('another feature calls the place bag.wear_changed and the bag re-reads', () async {
    final before = WearChanged.changed.value;
    final answer = await bagWearChangedEntry.get<Future<Map<String, Object?>> Function(Map<String, Object?>)>('call')!(const {});
    expect(answer['ok'], true);
    expect(WearChanged.changed.value, before + 1);
  });
}

MyBagModel _bag(int id, {bool worn = false}) => MyBagModel(
      name: 'a$id',
      isDress: worn ? 1 : 0,
      isUsed: worn,
      expire: '5',
      id: id,
      image: '',
      type: '5',
      targetId: 0,
      svg: '',
      use: false,
      using: 0,
      imageType: 'png',
    );

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeBagRepository implements BaseBagRepository {
  _FakeBagRepository(this.byType);

  final Map<String, List<MyBagModel>> byType;
  final List<String> requested = [];

  @override
  ResultFuture<BaseResponse<List<MyBagModel>>> fetchMyBag(
      {required String type}) async {
    requested.add(type);
    return Right(BaseResponse<List<MyBagModel>>(
        success: true, message: '', data: byType[type] ?? const []));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
