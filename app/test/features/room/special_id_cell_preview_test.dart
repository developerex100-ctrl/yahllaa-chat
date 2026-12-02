// A special ID in the store or the bag is previewed on my own profile
// card, wearing THIS ID's value (title, not the admin's label), color and
// effect. The tap goes from the cell to the card with nothing lost on the way.
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/components/id_look/id_look_model.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/profile/uid/uid_places.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/room_look_previews.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/badges/data/user_badges_model.dart';
import 'package:general/src/features/mall/data/model/mall_model.dart';
import 'package:general/src/features/mall/data/model/my_bag_model.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/special_id/special_id.dart';
import 'package:general/src/features/badges/domain/badges_use_cases.dart';
import 'package:general/src/features/badges/bloc/get_user_badges_bloc.dart';
import 'package:general/src/features/room/data/model/extra_profile_data_model.dart';
import 'package:general/src/features/room/domain/use_case/extra_profile_data_uc.dart';
import 'package:general/src/features/room/presentation/component/profile/bloc/extra_data_profile_bloc.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_card_preview.dart';

/// Use cases that never answer, so the card's own fetches stay pending.
class _HangExtra implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) =>
      Completer<Either<NetworkExceptions, BaseResponse<ExtraProfileDataModel>>>()
          .future;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _HangBadges implements UserBadgeUc {
  @override
  ResultFuture<BaseResponse<UserBadgesModel>> call(int params) =>
      Completer<Either<NetworkExceptions, BaseResponse<UserBadgesModel>>>()
          .future;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeExtraBloc extends FetchExtraDataBloc {
  _FakeExtraBloc() : super(_HangExtra());
}

class _FakeBadgesBloc extends GetUserBadgesBloc {
  _FakeBadgesBloc() : super(userBadgeUc: _HangBadges());
}

class _Repo implements BaseBagRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

const _style = {'color': '#E91E63', 'animation': 'neon'};

MallModel _mall({String title = '555', String name = 'admin label'}) =>
    MallModel.fromJson({
      'id': 1,
      'name': name,
      'title': title,
      'price': 10,
      'id_style': _style,
    });

void main() {
  Places.register(publicIdPlace, userUidEntry);
  registerRoomLookPreviews();
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('sid_cell').path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  setUp(() async {
    await di.reset();
    di.registerSingleton<MyBagBloc>(MyBagBloc(
        getBackPackUseCase:
            GetBackBagUseCase(repository: _Repo())));
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerFactory<FetchExtraDataBloc>(() => _FakeExtraBloc());
    di.registerFactory<GetUserBadgesBloc>(() => _FakeBadgesBloc());
    MyDataModel.fromJson({'id': 7, 'name': 'Mohamed Real', 'uid': '4108'});
  });

  tearDown(() async {
    MyDataModel.getInstance().clearInstance();
    await di.reset();
  });

  Future<void> tapAndExpect(
    WidgetTester tester,
    Widget cell,
    Key key, {
    required String value,
  }) async {
    await tester.runAsync(() async => tester.pumpWidget(_app(cell)));
    await tester.pump();
    await tester.tap(find.byKey(key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final card =
        tester.widget<ProfileCardPreview>(find.byType(ProfileCardPreview));
    expect(card.idValue, value);
    expect(card.idStyle, const ImageColorModel(color: '#E91E63', animation: 'neon'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  group('store cell', () {
    setUpAll(() => StoreKinds.register(const SpecialIdStoreKind()));

    testWidgets('previews the title with the ware color and effect',
        (tester) async {
      await tapAndExpect(
        tester,
        MallProductItem(data: _mall(), tabType: MallOrBagType.kind, wareType: 25),
        SpecialIdStoreKind.cellKey,
        value: '555',
      );
    });

    testWidgets('with no title it previews the name', (tester) async {
      await tapAndExpect(
        tester,
        MallProductItem(
            data: _mall(title: '', name: '777'),
            tabType: MallOrBagType.kind, wareType: 25),
        SpecialIdStoreKind.cellKey,
        value: '777',
      );
    });
  });
}
