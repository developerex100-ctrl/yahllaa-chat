import 'package:general/src/components/idempotency_key/idempotency_key.dart';
import 'package:general/src/features/payment_gateways/charge_agency_end_points.dart';
import 'package:general/src/features/agency/agency_end_points.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/data/data_source/agency_remotely_data_source.dart';
import 'package:general/src/features/payment_gateways/data/remotely_data_source/charge_agency_remote_data_source.dart';
import 'package:general/src/components/agency_kit/charge_to_param.dart';

/// K29 (agencies) - the three charge buttons the app really has (agencies/charge_to,
/// agencies/charge_dollar_for_owner, agencies/charge-agency) send an Idempotency-Key.
///
/// The server wires `idempotent:charge.*` on them with the key OPTIONAL
/// (idempotency.enforce_key = false) and with no header-less dedupe, so until the app sends
/// the header the guard protects nothing. This pins the app half:
///
/// 1. one key per press: the param mints it at construction, a retry of the same request
///    resends the same object (same key), the next press is a new object (new key);
/// 2. the key fits the server contract: at most 120 characters, never the reserved `auto:`
///    prefix;
/// 3. each of the three data-source calls puts it on the request as the Idempotency-Key header.
///
/// Mutation: delete `headers: {IdempotencyKey.header: ...}` from any one call and exactly that
/// call's case fails.
void main() {
  group('ChargeToParam.idempotencyKey', () {
    test('five presses mint five different keys', () {
      final keys = List.generate(
        5,
        (_) => ChargeToParam(userId: '1', amount: '10').idempotencyKey,
      );

      expect(keys.toSet().length, 5);
    });

    test('a retry resends the same object, so the same key', () {
      final param = ChargeToParam(userId: '1', amount: '10');

      expect(List.generate(3, (_) => param.idempotencyKey).toSet().length, 1);
    });

    test('the key respects the server contract', () {
      final key = ChargeToParam(userId: '1', amount: '10').idempotencyKey;

      expect(key.isNotEmpty, isTrue);
      expect(key.length, lessThanOrEqualTo(120));
      expect(key.startsWith('auto:'), isFalse, reason: "'auto:' is reserved for the server's header-less claims");
    });

    test('two requests with the same fields are still two presses', () {
      final a = ChargeToParam(userId: '1', amount: '10');
      final b = ChargeToParam(userId: '1', amount: '10');

      expect(a, equals(b), reason: 'value equality ignores the key');
      expect(a.idempotencyKey, isNot(b.idempotencyKey));
    });
  });

  group('the three charge calls put the key on the request', () {
    late _CapturingDio dio;
    late AgencyRemotelyDataSource source;

    setUp(() {
      dio = _CapturingDio();
      source = AgencyRemotelyDataSource(dio);
    });

    test('agencies/charge_to', () async {
      final param = ChargeToParam(userId: '7', amount: '5', userType: 'user');

      await source.chargeToUsers(param);

      expect(dio.lastPath, AgencyEndPoints.chargeTo);
      expect(dio.lastHeaders?[IdempotencyKey.header], param.idempotencyKey);
    });

    test('agencies/charge_dollar_for_owner', () async {
      final param = ChargeToParam(userId: '7', amount: '5', userType: 'user');

      await source.chargeDollarsForUsers(param);

      expect(dio.lastPath, AgencyEndPoints.chargeDollarsForUser);
      expect(dio.lastHeaders?[IdempotencyKey.header], param.idempotencyKey);
    });

    test('agencies/charge-agency', () async {
      final param = ChargeToParam(userId: '7', amount: '5', userType: 'agency');

      await ChargeAgencyRemotelyDataSource(dio).chargeCoinForUsers(param);

      expect(dio.lastPath, ChargeAgencyEndPoints.chargeCoinForUser);
      expect(dio.lastHeaders?[IdempotencyKey.header], param.idempotencyKey);
    });
  });
}

/// Records the last POST and answers with an empty success body.
class _CapturingDio implements DioFactory {
  String? lastPath;
  Map<String, dynamic>? lastHeaders;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    lastPath = path;
    lastHeaders = headers;

    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{'success': true, 'message': 'ok', 'data': <String, dynamic>{}},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}
