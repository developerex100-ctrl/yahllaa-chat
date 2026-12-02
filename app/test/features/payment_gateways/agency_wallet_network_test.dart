// The calls of the charging agency's wallet as they leave the app: the path, the verb, the body, and the Idempotency-Key header the SCREEN chose (the data source
// never makes one). The answer to a typed ID that nobody has is an empty list, not an error. The factory here records what it was asked and answers from a script.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/idempotency_key/idempotency_key.dart';
import 'package:general/src/core/index.dart' show DioFactory;
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/attempt_key.dart';
import 'package:general/src/features/payment_gateways/data/remotely_data_source/charge_agency_remote_data_source.dart';

class _Call {
  _Call(this.verb, this.path, this.data, this.headers, this.query);
  final String verb;
  final String path;
  final Object? data;
  final Map<String, dynamic>? headers;
  final Map<String, dynamic>? query;
}

class _Net implements DioFactory {
  final List<_Call> calls = [];
  Object? answer = <String, Object?>{'data': <String, Object?>{}};
  DioException? failWith;

  Response<dynamic> _reply(String path) {
    final fail = failWith;
    if (fail != null) throw fail;
    return Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: answer);
  }

  @override
  Future<Response<dynamic>> get(String path, {Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, bool forceRefresh = false, Duration? cacheDuration, ProgressCallback? onSendProgress, CancelToken? cancelToken}) async {
    calls.add(_Call('GET', path, null, headers, queryParameters));
    return _reply(path);
  }

  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) async {
    calls.add(_Call('POST', path, data, headers, queryParameters));
    return _reply(path);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DioException _status(int code) => DioException(
      requestOptions: RequestOptions(path: 'x'),
      response: Response<dynamic>(requestOptions: RequestOptions(path: 'x'), statusCode: code, data: {'message': 'no'}),
      type: DioExceptionType.badResponse,
    );

Map<String, Object?> _topup() => {
      'data': {'id': 5, 'coins': '1000', 'usd': '5.00', 'usd_due': '5.00', 'status': 'pending', 'created_at': 'x'}
    };

Map<String, Object?> _withdraw() => {
      'data': {'id': 1, 'method': 'Bank', 'coins': '1000', 'usd': '1', 'fee': '0', 'net': '1', 'status': 'pending', 'created_at': 'x'}
    };

void main() {
  late _Net net;
  late ChargeAgencyRemotelyDataSource source;

  setUp(() {
    net = _Net();
    source = ChargeAgencyRemotelyDataSource(net);
  });

  group('the money calls carry the key they were handed, to the path the server serves', () {
    test('a top-up request', () async {
      net.answer = _topup();
      await source.sendTopup(coinId: 7, receipt: 'agency-topup/a.png', idempotencyKey: 'k-topup');
      final c = net.calls.single;
      expect(c.verb, 'POST');
      expect(c.path, endsWith('/agencies/topup/requests'));
      expect(c.headers, {IdempotencyKey.header: 'k-topup'});
      expect(c.data, {'coin_id': 7, 'receipt': 'agency-topup/a.png'});
    });

    test('a withdrawal request', () async {
      net.answer = _withdraw();
      await source.sendWithdraw(coins: '1000', methodId: 3, fields: {9: '123'}, expectedNet: '1.0000', idempotencyKey: 'k-withdraw');
      final c = net.calls.single;
      expect(c.verb, 'POST');
      expect(c.path, endsWith('/agencies/withdraw/requests'));
      expect(c.headers, {IdempotencyKey.header: 'k-withdraw'});
      expect(c.data, {'coins': '1000', 'method_id': 3, 'fields': {'9': '123'}, 'expected_net': '1.0000'});
    });

    test('a transfer of coins to a person and to an agency', () async {
      await source.transferCoins(kind: ResolveKind.user, ref: '41', amount: '10', idempotencyKey: 'k-user');
      await source.transferCoins(kind: ResolveKind.agency, ref: '7', amount: '20', idempotencyKey: 'k-agency');
      expect(net.calls.map((c) => c.path), everyElement(endsWith('/agencies/charge-agency')));
      expect(net.calls.every((c) => c.verb == 'POST'), isTrue);
      expect(net.calls[0].headers, {IdempotencyKey.header: 'k-user'});
      expect(net.calls[1].headers, {IdempotencyKey.header: 'k-agency'});
      expect(net.calls[0].data, {'type': 'user', 'id': '41', 'amount': '10'});
      expect(net.calls[1].data, {'type': 'agency', 'id': '7', 'amount': '20'});
    });

    test('the agent himself is a person of the transfer of coins: the agency coins, never the host dollars (charge_to)', () async {
      await source.transferCoins(kind: ResolveKind.self, ref: '3', amount: '50', idempotencyKey: 'k-self');
      final c = net.calls.single;
      expect(c.verb, 'POST');
      expect(c.path, endsWith('/agencies/charge-agency'));
      expect(c.path, isNot(contains('charge_to')));
      expect(c.headers, {IdempotencyKey.header: 'k-self'});
      expect(c.data, {'type': 'user', 'id': '3', 'amount': '50'});
    });

    test('the same key twice goes out twice: the data source makes no key of its own', () async {
      await source.transferCoins(kind: ResolveKind.user, ref: '41', amount: '10', idempotencyKey: 'same');
      await source.transferCoins(kind: ResolveKind.user, ref: '41', amount: '10', idempotencyKey: 'same');
      expect(net.calls.map((c) => c.headers?[IdempotencyKey.header]), ['same', 'same']);
    });
  });

  group('the typed ID', () {
    test('asks the resolve with the text as a query, never inside the path', () async {
      net.answer = {'data': <Object?>[]};
      await source.resolve('7000123');
      final c = net.calls.single;
      expect(c.verb, 'GET');
      expect(c.path, endsWith('/agencies/resolve'));
      expect(c.query, {'q': '7000123'});
    });

    test('a 404 is nothing found: an empty list', () async {
      net.failWith = _status(404);
      expect(await source.resolve('999'), isEmpty);
    });

    test('any other failure is still a failure', () async {
      net.failWith = _status(500);
      await expectLater(source.resolve('999'), throwsA(isA<DioException>()));
      net.failWith = DioException(requestOptions: RequestOptions(path: 'x'), type: DioExceptionType.connectionError);
      await expectLater(source.resolve('999'), throwsA(isA<DioException>()));
    });
  });

  group('the key of a press (AttemptKey)', () {
    test('the same payload keeps the key; another payload is a new request', () {
      final k = AttemptKey();
      final first = k.of('a|10');
      expect(k.of('a|10'), first);
      expect(k.of('a|11'), isNot(first));
    });

    test('a lost answer (no response, a timeout, a 5xx) keeps the key; a success and a final 4xx renew it', () {
      final k = AttemptKey();
      final key = k.of('p');
      k.settled(DioException(requestOptions: RequestOptions(path: 'x'), type: DioExceptionType.connectionError));
      expect(k.of('p'), key);
      k.settled(_status(503));
      expect(k.of('p'), key);
      k.settled(_status(429));
      expect(k.of('p'), key, reason: 'told to wait, not refused');
      k.settled(_status(422));
      final afterRefusal = k.of('p');
      expect(afterRefusal, isNot(key));
      k.settled();
      expect(k.of('p'), isNot(afterRefusal), reason: 'a success ends the press');
    });
  });
}
