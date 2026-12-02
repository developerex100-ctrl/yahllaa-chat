// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
// The store and the bag tabs come from one list (StoreTab), and the
// wabble is the last tab of both. These tests pin the list itself, its strings
// in every language, and that a tab loads, lands and is selected in its own
// slot without touching the other tabs.
import '../../support/translation_files.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  group('StoreTab', () {
    test('every tab has its own ware type, select index and MallOrBagType', () {
      const tabs = StoreTab.values;
      expect(tabs.map((t) => t.wareType).toSet().length, tabs.length);
      expect(tabs.map((t) => t.type).toSet().length, tabs.length);
      expect([for (final t in tabs) t.bagSelectIndex],
          [for (var i = 0; i < tabs.length; i++) i],
          reason: 'the bag selects by this index; it follows the tab order');
    });

    test('the wabble is ware type 12, taken off by pack id', () {
      expect(StoreTab.wabble.wareType, 12,
          reason: 'WearService: 12 is the wabble');
      expect(StoreTab.wabble.takeOffCode, '12',
          reason: 'PackController::takeOffInput accepts 12 with item_id');
      expect(StoreTab.values.last, StoreTab.wabble);
      expect(StoreTab.of(MallOrBagType.wabble), StoreTab.wabble);
      expect(StoreTab.byWareType(12), StoreTab.wabble);
      expect(StoreTab.byWareType(7), isNull);
    });

    test('the tab labels and empty states exist in all five languages', () {
      for (final lang in AppLanguage.builtIn.map((l) => l.code).where((c) => c != 'en')) {
        final json = translationsOf('$lang')
            as Map<String, dynamic>;
        for (final tab in StoreTab.values) {
          for (final key in [tab.label, tab.emptyTitle, tab.emptySub]) {
            expect((json[key] ?? '').toString().trim(), isNotEmpty,
                reason: '$lang.json is missing "$key" (tab ${tab.name})');
          }
        }
      }
    });
  });

  group('wabble tab', () {
    test('the mall loads ware type 12 into its own slot only', () async {
      final repo = _FakeMallRepository({
        12: Right(BaseResponse<List<MallModel>>(
            success: true,
            message: '',
            data: [MallModel(id: 'w1', name: 'w1', price: 5, imageType: 'png')])),
      });
      final bloc = MallBloc(
          getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: repo));

      bloc.add(GetMallTabEvent(wareType: StoreTab.wabble.wareType));
      await _settle();

      expect(repo.requestedTypes, [12]);
      expect(bloc.state.tab(12).items.single.id, 'w1');
      expect(bloc.state.tab(7).items, isEmpty);
      await bloc.close();
    });

    test('the bag loads type 12, selects the worn one, and wear is exclusive',
        () async {
      final repo = _FakeBagRepository({
        '12': [_bag(1), _bag(2, dress: 1)],
        '7': [_bag(7)],
      });
      final bloc = MyBagBloc(
          getBackPackUseCase: GetBackBagUseCase(repository: repo));

      bloc.add(loadBagEventFor(StoreTab.wabble, isLoading: true));
      await _settle();
      expect(repo.requested, ['12']);
      expect(bloc.state.requestFor(StoreTab.wabble), RequestState.loaded);
      expect(bloc.state.selectedFor(StoreTab.wabble)?.id, 2);

      bloc.add(const LocalChangeDataEvent(
          itemId: '1', tabType: MallOrBagType.wabble, useType: true));
      await _settle();
      final bag = bloc.state.bagFor(StoreTab.wabble);
      expect(bag.firstWhere((e) => e.id == 1).isUsed, isTrue);
      expect(bag.firstWhere((e) => e.id == 2).isUsed, isFalse);

      bloc.add(SelectBagItemEvent(
          selectedItem: null, type: StoreTab.wabble.bagSelectIndex));
      await _settle();
      expect(bloc.state.isClearedFor(StoreTab.wabble), isTrue);
      await bloc.close();
    });
  });
}

MyBagModel _bag(int id, {int dress = 0}) => MyBagModel(
      name: 'a$id',
      isDress: dress,
      isUsed: false,
      expire: '5',
      id: id,
      image: '',
      type: '7',
      targetId: 0,
      svg: '',
      use: false,
      using: 0,
      imageType: 'png',
    );

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeMallRepository implements BaseMallMyBagRepository {
  _FakeMallRepository(this.byType);

  final Map<int, Either<NetworkExceptions, BaseResponse<List<MallModel>>>>
      byType;
  final List<int> requestedTypes = [];

  @override
  ResultFuture<BaseResponse<List<MallModel>>> fetchMall(
      {required int type}) async {
    requestedTypes.add(type);
    return byType[type] ??
        Right(BaseResponse<List<MallModel>>(
            success: true, message: '', data: const []));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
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
