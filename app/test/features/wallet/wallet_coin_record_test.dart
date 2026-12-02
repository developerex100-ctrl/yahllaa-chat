import 'package:general/src/components/paged_log/page_param.dart';
import 'package:general/src/features/mall/mall_routes.dart';
import 'package:general/src/features/wallet/wallet_routes.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/parameters.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/wallet/data/model/my_store_model.dart';
import 'package:general/src/features/wallet/data/model/coins_log_model.dart';
import 'package:general/src/features/wallet/domain/base_repo/wallet_base_repository.dart';
import 'package:general/src/features/wallet/domain/use_case/coins_log_uc.dart';
import 'package:general/src/features/wallet/presentation/bloc/coins_log/coins_log_bloc.dart';
import 'package:general/src/features/wallet/wallet_module.dart';
import 'package:general/src/features/wallet/wallet_slots.dart';

/// The wallet's coin record: the row the server sends, the paged list, and the
/// "record" button of the coin card that exists only while the wallet is there.
class _Repo extends WalletBaseRepository {
  final List<int> asked = [];
  bool failFirst = false;

  @override
  ResultFuture<MyStoreModel> myStore() async => const Right(MyStoreModel());

  @override
  ResultFuture<BaseResponse<List<CoinsLogModel>>> coinsLog(
      PageParam param) async {
    asked.add(param.page);
    if (failFirst) return const Left(UnexpectedError());
    return Right(BaseResponse(
      success: true,
      message: 'ok',
      data: [
        CoinsLogModel(id: param.page * 10 + 1, amount: 5, title: 'p${param.page}'),
        CoinsLogModel(id: param.page * 10 + 2, amount: -3, title: 'q${param.page}'),
      ],
      paginates: const PaginatesModel(currentPage: 1, lastPage: 2),
    ));
  }
}

void main() {
  tearDown(() {
    AppFeatures.reset();
  });

  test('a row is read as the server sends it (signed amount, nullable names)', () {
    final row = CoinsLogModel.fromJson({
      'id': 9,
      'type': 'gift',
      'title': 'Gift',
      'sub_type': null,
      'item_name': 'rose',
      'amount': -40,
      'amount_before': 100.5,
      'is_credit': false,
      'created_at': '2026-10-20 10:00',
    });
    expect(row.id, 9);
    expect(row.amount, -40);
    expect(row.isCredit, isFalse);
    expect(row.subType, isNull);
    expect(row.itemName, 'rose');
    expect(row.amountBefore, 100.5);
    // anything that is not a map is an empty row, never a crash
    expect(CoinsLogModel.fromJson('x').id, isNull);
  });

  test('the list loads page 1, then the next page appends, and a refresh starts over', () async {
    final repo = _Repo();
    final bloc = CoinsLogBloc(CoinsLogUC(repository: repo));
    bloc.add(const GetCoinsLogEvent());
    await bloc.stream.firstWhere((s) => s.data != null);
    expect(bloc.state.data!.length, 2);
    expect(bloc.state.canLoadMore, isTrue);

    bloc.add(const GetCoinsLogEvent(isFirstLoading: false));
    await bloc.stream.firstWhere((s) => (s.data?.length ?? 0) == 4);
    expect(repo.asked, [1, 2]);
    expect(bloc.state.currentPage, 2);

    bloc.add(const GetCoinsLogEvent(isRefresh: true));
    await bloc.stream.firstWhere((s) => s.data?.length == 2);
    expect(repo.asked.last, 1);
    await bloc.close();
  });

  test('a failed first load shows the error state and keeps no rows', () async {
    final repo = _Repo()..failFirst = true;
    final bloc = CoinsLogBloc(CoinsLogUC(repository: repo));
    bloc.add(const GetCoinsLogEvent());
    final s = await bloc.stream.firstWhere((s) => s.error.isNotEmpty);
    expect(s.data, isNull);
    await bloc.close();
  });

  group('the route', () {
    test('only the record route is answered, and only while the switch is open', () {
      final module = WalletModule();
      const open = RouteSettings(name: WalletRoutes.coinsLogScreen);
      expect(module.generateRoute(open), isNotNull);
      expect(module.generateRoute(const RouteSettings(name: WalletRoutes.coinsPage)), isNotNull);
      expect(module.generateRoute(const RouteSettings(name: MallRoutes.bag)), isNull);
      AppFeatures.applyFromJson({walletFeature: {'enabled': false}});
      expect(module.generateRoute(open), isNull);
    });
  });
}
