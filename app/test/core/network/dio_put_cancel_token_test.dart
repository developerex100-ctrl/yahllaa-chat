import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

class _Adapter implements HttpClientAdapter {
  RequestOptions? seen;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    seen = options;
    return ResponseBody.fromString('{}', 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

// DioFactory builds its client from the build's API host, so run with
//   flutter test --dart-define=API_BASE_URL=https://api.example.test test/core/network/dio_put_cancel_token_test.dart
// Without it the tests are skipped (a bare "/api" is not a URL Dio accepts).
final String? _needsHost =
    EndPoints.domainURL.isEmpty ? 'run with --dart-define=API_BASE_URL=https://api.example.test' : null;

void main() {
  test('put hands the caller\'s cancel token to the request', skip: _needsHost, () async {
    final adapter = _Adapter();
    final factory = DioFactory();
    factory.dio = Dio()..httpClientAdapter = adapter;
    final token = CancelToken();

    await factory.put('/i18n/x', data: {'a': 1}, cancelToken: token);

    expect(adapter.seen!.cancelToken, same(token));
  });

  test('put without a token still uses the factory\'s own', skip: _needsHost, () async {
    final adapter = _Adapter();
    final factory = DioFactory();
    factory.dio = Dio()..httpClientAdapter = adapter;

    await factory.put('/i18n/x', data: {'a': 1});

    expect(adapter.seen!.cancelToken, same(factory.cancelToken));
  });
}
