import 'package:general/src/features/agency/domain/my_agency.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/index.dart' show ResultFuture;
import 'package:general/src/features/agency/data/model/information_agency_model.dart';
import 'package:general/src/features/agency/domain/base_repository/agency_base_repository.dart';
import 'package:general/src/features/agency/domain/use_case/information_agnecy_uc.dart';
import 'package:dartz/dartz.dart';

class _Repo implements AgencyBaseRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records which agency the screen asked about.
class _RecordingUC extends InformationAgencyUC {
  _RecordingUC() : super(repository: _Repo());
  final asked = <String>[];

  @override
  ResultFuture<BaseResponse<InformationAgencyModel>> call(params) async {
    asked.add(params.agencyId);
    return Right(BaseResponse<InformationAgencyModel>(
        data: const InformationAgencyModel(id: 14), message: '', success: true));
  }
}

InformationAgencyEvent _ev({String? agencyId}) =>
    InformationAgencyEvent(month: '10', year: '2026', agencyId: agencyId);

void main() {
  tearDown(() => const MyDataModel().clearInstance());

  test('without the own agency in the profile it does not ask about agency 1',
      () async {
    MyDataModel.fromJson({'id': 183, 'name': 'x'});
    expect(MyDataModel.getInstance().myAgencyModel, isNull);
    final uc = _RecordingUC();
    final bloc = InformationAgencyBloc(informationAgencyUC: uc);

    bloc.add(_ev());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(uc.asked, isEmpty);
    expect(bloc.state.requestState, RequestState.error);
    await bloc.close();
  });

  test('with the own agency in the profile it asks about exactly that one',
      () async {
    MyDataModel.fromJson({
      'id': 184,
      'agency': {'id': 14, 'name': 'a', 'status': 1, 'image': '', 'member_count': 1}
    });
    final uc = _RecordingUC();
    final bloc = InformationAgencyBloc(informationAgencyUC: uc);

    bloc.add(_ev());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(uc.asked, ['14']);
    expect(bloc.state.requestState, RequestState.loaded);
    await bloc.close();
  });

  test('an explicit agency id (someone else\'s agency page) is asked as given',
      () async {
    MyDataModel.fromJson({'id': 185});
    final uc = _RecordingUC();
    final bloc = InformationAgencyBloc(informationAgencyUC: uc);

    bloc.add(_ev(agencyId: '77'));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(uc.asked, ['77']);
    await bloc.close();
  });
}
