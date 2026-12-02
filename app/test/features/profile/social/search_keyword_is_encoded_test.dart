import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/social/data/data_source/social_remote_data_source.dart';
import 'package:general/src/features/profile/social/domain/fff_parameter.dart';

class _Dio extends Fake implements DioFactory {
  String? path;
  Map<String, dynamic>? query;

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
    this.path = path;
    query = queryParameters;
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path, queryParameters: queryParameters ?? {}),
      data: {'success': true, 'message': '', 'data': []},
    );
  }

  /// What reaches the server: the path with the query string Dio builds.
  Map<String, String> get sent => Uri.parse(path!).replace(queryParameters: {
        ...Uri.parse(path!).queryParameters,
        ...?query?.map((k, v) => MapEntry(k, '$v')),
      }).queryParameters;
}

void main() {
  const word = 'a&b#c+d=e';

  test('a relations search keeps the keyword whole when it holds & # + =', () async {
    final dio = _Dio();
    await SocialRemoteDataSourceImp(dioFactory: dio)
        .getFriendsOrFollowers(const FFFParameter(type: '3', page: 2, keyWord: word));
    expect(dio.path, isNot(contains('?')));
    expect(dio.sent, {'keywords': word, 'type': '3', 'page': '2'});
  });

  test('a visitors search keeps the keyword whole when it holds & # + =', () async {
    final dio = _Dio();
    await SocialRemoteDataSourceImp(dioFactory: dio).getVisitors(page: const FFFParameter(type: '5', page: 1, keyWord: word));
    expect(dio.path, isNot(contains('?')));
    expect(dio.sent, {'keywords': word, 'page': '1'});
  });
}
