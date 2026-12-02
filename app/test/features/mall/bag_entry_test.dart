// The bag is reached from inside the store (the button at the top of the store page); the profile menu holds its row too, drawn by the mico look only.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/domain/mall_bag_use_case/send_from_mall_use_case.dart';
import 'package:general/src/features/mall/mall_module.dart';
import 'package:general/src/features/mall/presentation/mall/bloc/mall_send_bloc/mall_send_bloc.dart';
import 'package:general/src/features/mall/mall_routes.dart';
import 'package:general/src/features/mall/mall_strings.dart';

class _MallRepo implements BaseMallMyBagRepository {
  @override
  ResultFuture<BaseResponse<List<MallModel>>> fetchMall({required int type}) async =>
      Right(BaseResponse<List<MallModel>>(success: true, message: '', data: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_bag_entry');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async => Hive.close());
  tearDown(() async {
    profileMenuEntries.clear();
    await di.reset();
  });

  test('the profile menu carries the store row and the bag row, and only the mico look draws the bag', () {
    profileMenuEntries.clear();
    MallModule().registerDependencies(di);
    expect(profileMenuEntries.visible().map((e) => e.id), [mallMenuEntryId, bagMenuEntryId]);
    final bag = profileMenuEntries.visible().firstWhere((e) => e.id == bagMenuEntryId);
    for (final skin in const ['classic', 'header_art', 'grid', 'chips']) {
      expect(bag.spotIn(ProfileMenuSkin(skin)), ProfileMenuSpot.hidden, reason: skin);
    }
    expect(bag.spotIn(const ProfileMenuSkin('mico')), ProfileMenuSpot.standard);
  });

  testWidgets('the store page has a My Bag button that opens the bag, and no Mine button', (t) async {
    final repo = _MallRepo();
    di.registerLazySingleton(() => MallBloc(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: repo)));
    di.registerLazySingleton(() => MallBuyBloc(buyUseCase: BuyFromMallUseCase(mallBagBaseRepository: repo)));
    di.registerLazySingleton(() => MallSendBloc(sendUseCase: SendFromMallUseCase(mallBagBaseRepository: repo)));
    String? opened;
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: const MallPage(),
        onGenerateRoute: (settings) {
          opened = settings.name;
          return MaterialPageRoute(settings: settings, builder: (_) => const SizedBox());
        },
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text(MallStrings.myBag), findsOneWidget);
    expect(find.text(StringManager.mine), findsNothing);
    await t.tap(find.text(MallStrings.myBag));
    await t.pump(const Duration(milliseconds: 300));
    expect(opened, MallRoutes.bag);
  });
}
