import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/agency_kit/charge_to_param.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency_parameters.dart';
import 'package:general/src/features/agency/domain/use_case/search_user_agency_uc.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/search_manager/search_user_agency_bloc.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/agency_charge_target_picker.dart';
import 'package:general/src/features/payment_gateways/data/remotely_data_source/charge_agency_remote_data_source.dart';

/// Owner rule 2026-11-05: the number on a card (the public uid, a worn special id) is for finding a person; once he is picked, the
/// charge goes by his users.id. The picked user carries both: id '7', shown number '5000'. The id the charge screen reads from the
/// picker (`pickedId`) and the `id` the charge-agency call puts on the wire must be '7', never '5000'.
///
/// Mutation: make the picker's `pickedId` read `.uid`, or the data source send `params.uid`-like text, and the case fails.
void main() {
  late SearchUserAgencyBloc bloc;

  setUp(() {
    bloc = SearchUserAgencyBloc(_NoSearch());
    if (di.isRegistered<SearchUserAgencyBloc>()) di.unregister<SearchUserAgencyBloc>();
    di.registerSingleton<SearchUserAgencyBloc>(bloc);
  });

  tearDown(() async {
    await di.unregister<SearchUserAgencyBloc>();
    await bloc.close();
  });

  Future<void> pick() async {
    bloc.add(const UserSelectedEvent(
      param: SearchUserAgencyParam(type: 'user', id: '7', uid: '5000', name: 'B'),
    ));
    await bloc.stream.first;
  }

  test('the picker hands the charge screen the users.id, not the shown number', () async {
    await pick();

    final pickedId = agencyChargeTargetPicker.get<String? Function()>('pickedId')!;

    expect(pickedId(), '7');
    expect(pickedId(), isNot('5000'));
  });

  test('the charge-agency request carries the picked users.id as id', () async {
    await pick();
    final dio = _CapturingDio();
    final pickedId = agencyChargeTargetPicker.get<String? Function()>('pickedId')!;

    await ChargeAgencyRemotelyDataSource(dio).chargeCoinForUsers(
      ChargeToParam(userId: pickedId() ?? '-1', amount: '25', userType: 'user'),
    );

    expect(dio.lastData?['id'], '7');
    expect(dio.lastData?['type'], 'user');
    expect(dio.lastData?.containsKey('uid'), isFalse);
  });
}

class _NoSearch implements SearchUserAgencyUc {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _CapturingDio implements DioFactory {
  Map<String, dynamic>? lastData;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    lastData = Map<String, dynamic>.from(data as Map);

    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{'success': true, 'message': 'ok', 'data': <String, dynamic>{}},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}
