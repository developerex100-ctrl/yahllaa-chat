import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency.dart' show AgencyBaseRepository;
import 'package:general/src/features/agency/data/model/agency_ranking_model.dart';
import 'package:general/src/features/agency/domain/use_case/fetch_agency_ranking_uc.dart';
import 'package:general/src/features/agency/presentation/ranking/agency_ranking_cubit.dart';

/// The agencies board owns its data now (it was four events in the ranking
/// screen's bloc). It must ask the server for the same four periods the screen
/// asked for, mark each period on its own, and not re-ask for what it already has.
class _FakeUc extends FetchAgencyRankingUC {
  _FakeUc() : super(_NoRepo());

  final calls = <String>[];
  final failing = <String>{};

  @override
  ResultFuture<BaseResponse<List<AgencyRankingModel>>> call(params) async {
    calls.add(params.date);
    expect(params.sendOrReceiver, '5');
    expect(params.isHome, '0');
    if (failing.contains(params.date)) return Left(const NoInternetConnection());
    return Right(BaseResponse(
        success: true, message: '', data: [_agency(int.parse(params.date) + 1)]));
  }
}

class _NoRepo implements AgencyBaseRepository {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

AgencyRankingModel _agency(int id) => AgencyRankingModel.fromJson({
      'id': id, 'name': 'A$id', 'notice': '', 'phone': '', 'img': '',
      'owner': {'id': 1, 'uid': 'u', 'diamonds': 0, 'name': 'o', 'gender': 0},
    });

void main() {
  test('loadMissing asks for the four periods the screen used to ask for', () async {
    final uc = _FakeUc();
    final cubit = AgencyRankingCubit(uc);

    cubit.loadMissing();
    await Future<void>.delayed(Duration.zero);

    expect(uc.calls.toSet(), {'0', '1', '2', '3'});
    expect(cubit.state.stateOf(AgencyRankPeriod.hour), RequestState.loaded);
    expect(cubit.state.listOf(AgencyRankPeriod.month)!.single.id, 4);
  });

  test('a period that failed is retried, the ones that loaded are not', () async {
    final uc = _FakeUc()..failing.add('2');
    final cubit = AgencyRankingCubit(uc);
    cubit.loadMissing();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.stateOf(AgencyRankPeriod.week), RequestState.offline);
    expect(cubit.state.stateOf(AgencyRankPeriod.day), RequestState.loaded);

    uc.calls.clear();
    uc.failing.clear();
    cubit.loadMissing();
    await Future<void>.delayed(Duration.zero);

    expect(uc.calls, ['2']);
    expect(cubit.state.stateOf(AgencyRankPeriod.week), RequestState.loaded);
  });
}
