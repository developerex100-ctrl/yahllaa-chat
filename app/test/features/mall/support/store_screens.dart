// The screens of the store, the bag, the send sheet and the visitor's entrance list on the real widgets, with fakes for what they ask the server.
// The contrast tests and the screenshot tool both start from here, so what they measure and what they draw is one thing.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/data/model/user_intro_model.dart';
import 'package:general/src/features/mall/domain/mall_bag_use_case/send_from_mall_use_case.dart';
import 'package:general/src/features/mall/domain/use_case/get_user_intro_use_case.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/presentation/bag/bloc/bag_send_bloc/bag_send_bloc.dart';
import 'package:general/src/features/mall/presentation/mall/bloc/mall_send_bloc/mall_send_bloc.dart';
import 'package:general/src/features/mall/presentation/user_intro/bloc/get_user_intro_bloc.dart';
import 'package:general/src/features/user_search/data/model/search_model.dart';
import 'package:general/src/features/user_search/domain/repository/user_search_repository.dart';
import 'package:general/src/features/user_search/domain/use_case/search_use_case.dart';
import 'package:general/src/features/user_search/presentation/search_screen/bloc/search_manager/search_bloc.dart';
import 'package:general/src/features/user_search/presentation/search_screen/bloc/search_manager/search_events.dart';

/// What the server answers the store, the bag, the people search and the visitor's entrance list. Anything else a screen asks for is a failure.
class StoreFakes implements BaseBagRepository, BaseMallMyBagRepository, UserSearchRepository {
  StoreFakes({this.arabic = false, this.empty = false});

  final bool arabic;

  /// A store that arrived empty (owner 2026-11-05): no product anywhere, in the store or in any bag.
  final bool empty;

  String _t(String en, String ar) => arabic ? ar : en;

  /// The bubble tab of the bag (the first tab): one worn (its `expire` is the date its clock ends, as the server sends it), three not.
  List<MyBagModel> get bagBubbles => [
        _row(1, _t('Gold bubble', 'فقاعة ذهبية'), worn: true, expire: '2027-12-31 00:00:00'),
        _row(2, _t('Rose bubble', 'فقاعة وردية'), days: 30),
        _row(3, _t('A bubble with a long name', 'فقاعة باسم طويل جدًا في الحقيبة'), days: 7),
        _row(4, _t('Ice bubble', 'فقاعة جليدية'), days: 30),
      ];

  MyBagModel _row(int id, String name, {bool worn = false, String expire = '', int days = 10}) => MyBagModel.fromJson({
        'id': id, 'name': name, 'type': 'bubble', 'target_id': 900 + id, 'is_used': worn, 'using': worn ? 1 : 0,
        'show_img': '', 'svg': '', 'expire': expire, 'days': days, 'is_dress': worn ? 1 : 0, 'image_type': 'png',
      });

  /// The bubble tab of the store (the first tab): six with a price.
  List<MallModel> get storeBubbles => [
        _ware(1, _t('Neon bubble', 'فقاعة نيون'), 120, 7),
        _ware(2, _t('Rose bubble', 'فقاعة وردية'), 250, 30),
        _ware(3, _t('Ocean bubble', 'فقاعة المحيط'), 400, 30),
        _ware(4, _t('A bubble with a long name', 'فقاعة باسم طويل جدًا في المتجر'), 90, 7),
        _ware(5, _t('Night bubble', 'فقاعة الليل'), 1500, 90),
        _ware(6, _t('Sun bubble', 'فقاعة الشمس'), 640, 30),
      ];

  MallModel _ware(int id, String name, int price, int days) =>
      MallModel(id: '$id', name: name, price: price, expire: days, image: '', imageType: 'png');

  /// What the visitor's honor tab lists of the entrances a user owns.
  List<UserIntroModel> get intros => [
        UserIntroModel(image: 'a.png', id: 1, count: 3),
        UserIntroModel(image: 'b.png', id: 2, count: 12),
        UserIntroModel(image: 'c.png', id: 3, count: 1),
        UserIntroModel(image: 'd.png', id: 4, count: 0),
      ];

  /// The people the send sheet lists.
  List<UserEntity> get people => [
        UserEntity(id: 1001, name: _t('Mona Ali', 'منى علي')),
        UserEntity(id: 1002, name: _t('Omar Hassan', 'عمر حسن')),
        UserEntity(id: 1003, name: _t('Layla Samir', 'ليلى سمير')),
      ];

  @override
  ResultFuture<BaseResponse<List<MyBagModel>>> fetchMyBag({required String type}) async =>
      Right(BaseResponse<List<MyBagModel>>(success: true, message: '', data: type == '5' && !empty ? bagBubbles : const []));

  /// How many times the store list was asked for (a pull-to-refresh asks again).
  int fetchMallCalls = 0;

  @override
  ResultFuture<BaseResponse<List<MallModel>>> fetchMall({required int type}) async {
    fetchMallCalls++;
    return Right(BaseResponse<List<MallModel>>(success: true, message: '', data: type == 5 && !empty ? storeBubbles : const []));
  }

  @override
  ResultFuture<BaseResponse<List<UserIntroModel>>> getUserIntro({required String userId}) async =>
      Right(BaseResponse<List<UserIntroModel>>(success: true, message: '', data: intros));

  @override
  ResultFuture<BaseResponse<SearchModel>> search(String keyWord, String? scope, String? page) async =>
      Right(BaseResponse<SearchModel>(success: true, message: '', data: SearchModel(users: people)));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}

/// A box for the app's settings, as the colours read the body theme from it.
Future<Directory> openStoreHive() async {
  final tmp = await Directory.systemTemp.createTemp('appgo_store_screens');
  Hive.init(tmp.path);
  await Hive.openBox(KeysManager.USER_BOX);
  return tmp;
}

/// Registers the blocs of the store, the bag, the people search and the entrance list over [fakes].
Future<void> registerStoreScreens(StoreFakes fakes) async {
  await di.reset();
  di.registerLazySingleton(() => MyBagBloc(getBackPackUseCase: GetBackBagUseCase(repository: fakes)));
  di.registerLazySingleton<UseUnUseBloc>(() => UseUnUseBloc(
        unUseBagItemUseCase: UnUseBagItemUseCase(repository: fakes),
        useBagItemUseCase: UseBagItemUseCase(repository: fakes),
      ));
  di.registerLazySingleton(() => BagSendBloc(sendUseCase: SendFromBagUseCase(repository: fakes)));
  di.registerLazySingleton(() => MallBloc(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: fakes)));
  di.registerLazySingleton(() => MallBuyBloc(buyUseCase: BuyFromMallUseCase(mallBagBaseRepository: fakes)));
  di.registerLazySingleton(() => MallSendBloc(sendUseCase: SendFromMallUseCase(mallBagBaseRepository: fakes)));
  di.registerLazySingleton(() => SearchBloc(searchUseCase: SearchUseCase(fakes)));
  di.registerFactory(() => GetUserIntroBloc(getUserIntroUseCase: GetUserIntroUseCase(baseRepositoryProfile: fakes)));
  // the people the send sheet lists are already in the search when it opens
  di<SearchBloc>().add(const SearchEvent(keyWord: 'a'));
}

/// Lets the loads the page asked for come back and the frames they cause finish.
Future<void> settleStore(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// The colour the nearest opaque ancestor of [of] paints behind it, or null when a picture is painted there (its colours are not a role).
Color? paintedBehind(WidgetTester tester, Finder of) {
  Color? found;
  var picture = false;
  tester.element(of.first).visitAncestorElements((e) {
    final w = e.widget;
    Color? c;
    if (w is Container) {
      final d = w.decoration;
      if (d is BoxDecoration && d.image != null) {
        picture = true;
        return false;
      }
      c = w.color ?? (d is BoxDecoration ? d.color : null);
    } else if (w is DecoratedBox && w.decoration is BoxDecoration) {
      final d = w.decoration as BoxDecoration;
      if (d.image != null) {
        picture = true;
        return false;
      }
      c = d.color;
    } else if (w is ColoredBox) {
      c = w.color;
    } else if (w is Material) {
      c = w.color;
    } else if (w is Scaffold) {
      c = w.backgroundColor;
    }
    if (c != null && c.a == 1) {
      found = c;
      return false;
    }
    return true;
  });
  return picture ? null : found;
}

/// An outlined button the store draws with `AppButton.solid`: the colour of its edge, of its label, and of its fill as they are on screen.
({Color edge, Color ink, Color? fill}) buttonColours(WidgetTester tester, Finder button) {
  final b = tester.widget<ElevatedButton>(button);
  final shape = b.style!.shape!.resolve(<WidgetState>{})! as RoundedRectangleBorder;
  final text = tester.widget<Text>(find.descendant(of: button, matching: find.byType(Text)));
  return (edge: shape.side.color, ink: text.style!.color!, fill: b.style!.backgroundColor?.resolve(<WidgetState>{}));
}
