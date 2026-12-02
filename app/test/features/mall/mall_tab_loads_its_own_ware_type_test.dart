// The mall is one bloc serving several tabs, each backed by a ware `type` on
// `GET mall?type=`: 5 = chat bubbles, 25 = special ids, 28 = profile frames.
// Each tab owns its own list + request state, and the first item of a fetched
// tab becomes the preview selection. A wrong type or a tab writing into its
// neighbour's slot shows the user items of another category at another price.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  group('MallBloc', () {
    test('the bubbles tab asks for ware type 5 and fills only its own slot',
        () async {
      final repo = _FakeMallRepository({
        5: _ok([_item('b1'), _item('b2')]),
      });
      final bloc = MallBloc(
          getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: repo));

      bloc.add(const GetBubbleMallEvent(isLoading: true));
      await _settle();

      expect(repo.requestedTypes, [5]);
      expect(bloc.state.bubbleMallRequest, RequestState.loaded);
      expect(bloc.state.bubblesMall.map((e) => e.id), ['b1', 'b2']);
      expect(bloc.state.selectedItem?.id, 'b1',
          reason: 'the first item of the tab is the preview selection');
      expect(bloc.state.emojisMall, isEmpty);
      expect(bloc.state.profileFramesMall, isEmpty);
      await bloc.close();
    });

    test('special ids use type 25 and profile frames use type 28', () async {
      final repo = _FakeMallRepository({
        25: _ok([_item('id1')]),
        28: _ok([_item('pf1')]),
      });
      final bloc = MallBloc(
          getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: repo));

      bloc.add(const GetMallTabEvent(wareType: 25));
      await _settle();
      bloc.add(const GetProfileFramesMallEvent());
      await _settle();

      expect(repo.requestedTypes, [25, 28]);
      expect(bloc.state.emojisMall.single.id, 'id1');
      expect(bloc.state.profileFramesMall.single.id, 'pf1');
      expect(bloc.state.selectedItem?.id, 'pf1');
      await bloc.close();
    });

    test('an empty tab is reported as empty and selects nothing', () async {
      final repo = _FakeMallRepository({5: _ok(const [])});
      final bloc = MallBloc(
          getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: repo));

      bloc.add(const GetBubbleMallEvent());
      await _settle();

      expect(bloc.state.bubbleMallRequest, RequestState.empty);
      expect(bloc.state.selectedItem, isNull);
      await bloc.close();
    });

    test('a failed tab is an error with the server message, other tabs intact',
        () async {
      final repo = _FakeMallRepository({
        25: _ok([_item('id1')]),
        5: const Left(BadRequest('mall closed')),
      });
      final bloc = MallBloc(
          getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: repo));

      bloc.add(const GetMallTabEvent(wareType: 25));
      await _settle();
      bloc.add(const GetBubbleMallEvent());
      await _settle();

      expect(bloc.state.bubbleMallRequest, RequestState.error);
      expect(bloc.state.bubbleMallMessage, 'mall closed');
      expect(bloc.state.emojisMallRequest, RequestState.loaded);
      expect(bloc.state.emojisMall.single.id, 'id1');
      await bloc.close();
    });

    test('selecting an item and switching tabs are plain state changes',
        () async {
      final bloc = MallBloc(
          getMallDataUseCase: GetMallDataUseCase(
              mallBagBaseRepository: _FakeMallRepository(const {})));

      bloc.add(SelectMallItemEvent(selectedItem: _item('x')));
      bloc.add(const ChangeAppBarUIMallEvent(index: 3));
      await _settle();

      expect(bloc.state.selectedItem?.id, 'x');
      expect(bloc.state.tabBarIndex, 3);
      await bloc.close();
    });
  });

  group('MallModel.fromJson', () {
    test('numeric ids become strings and numeric strings become ints', () {
      final model = MallModel.fromJson(const {
        'id': 17,
        'name': 'Rocket',
        'price': '250',
        'expire': '7',
        'image_type': 'svga',
      });

      expect(model.id, '17');
      expect(model.price, 250);
      expect(model.expire, 7);
      expect(model.imageType, 'svga');
    });

    test('missing fields fall back to empty values, a missing price stays null (no price shown)', () {
      final model = MallModel.fromJson(const {});

      expect(model.id, '');
      expect(model.price, isNull);
      expect(model.image, '');
    });
  });
}

MallModel _item(String id) =>
    MallModel(id: id, name: id, price: 10, imageType: 'png');

Either<NetworkExceptions, BaseResponse<List<MallModel>>> _ok(
        List<MallModel> items) =>
    Right(BaseResponse<List<MallModel>>(
        success: true, message: '', data: items));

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
    return byType[type] ?? _ok(const []);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
