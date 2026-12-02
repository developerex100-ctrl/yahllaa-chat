import 'package:general/src/features/levels/levels_end_points.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/data/levels_repository.dart';

class _Dio extends Fake implements DioFactory {
  final paths = <String>[];

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    bool forceRefresh = false,
    Duration? cacheDuration,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    paths.add(path);
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      data: {
        'success': true,
        'message': 'ok',
        'data': {
          'sender': [
            {'minlevel': 1, 'maxlevel': 9, 'badge': 'b.png'}
          ],
          'receiver': [],
        },
      },
    );
  }
}

void main() {
  test('levels badges read the badges endpoint with no query (the server never asked for a type) and parse the sender list', () async {
    final dio = _Dio();
    final result = await LevelsRepositoryImp(dioFactory: dio).levelsBadges();
    expect(dio.paths, [LevelsEndPoints.levelBadges]);
    expect(dio.paths.single, isNot(contains('?')));
    final badges = result.fold((l) => null, (r) => r.data!);
    expect(badges!.sender!.single.badge, 'b.png');
  });
}
