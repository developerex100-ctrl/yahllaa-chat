// A kind that brings its items from its own feature (StoreKind.loadExtra) has an empty list in the store itself.
// Its tab used to take its state from that empty list and read "nothing here" while the kind had items to show.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  tearDown(StoreKinds.clearForTest);

  test('the store list is empty but the kind has items: the tab is loaded and shows them', () async {
    StoreKinds.register(_ExtraKind(items: [_item('n1'), _item('n2')]));
    final bloc = MallBloc(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: _Repo()));

    bloc.add(const GetMallTabEvent(wareType: 77));
    await _settle();

    expect(bloc.state.tab(77).request, RequestState.loaded);
    expect(bloc.state.selectedItem?.id, 'n1');
    await bloc.close();
  });

  test('nothing in the store and nothing from the kind: the tab is empty', () async {
    StoreKinds.register(_ExtraKind(items: const []));
    final bloc = MallBloc(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: _Repo()));

    bloc.add(const GetMallTabEvent(wareType: 77));
    await _settle();

    expect(bloc.state.tab(77).request, RequestState.empty);
    await bloc.close();
  });
}

MallEntity _item(String id) => MallModel(id: id, name: id, price: 10, imageType: 'png');

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _ExtraKind extends StoreKind {
  _ExtraKind({required this.items});
  final List<MallEntity> items;

  @override
  int get wareType => 77;
  @override
  String get label => 'x';
  @override
  String get emptyTitle => 'x';
  @override
  String get emptySub => 'x';
  @override
  Future<Object?> loadExtra() async => items;
  @override
  List<MallEntity> visibleItems(List<MallEntity> items, Object? extra, int? picked) => (extra as List<MallEntity>?) ?? const [];
}

class _Repo implements BaseMallMyBagRepository {
  @override
  ResultFuture<BaseResponse<List<MallModel>>> fetchMall({required int type}) async =>
      Right(BaseResponse<List<MallModel>>(success: true, message: '', data: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}
