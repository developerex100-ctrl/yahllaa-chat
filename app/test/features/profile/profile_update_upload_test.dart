import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/domain/entities/profile_params.dart';

/// The profile update goes up with the photos. Without a readable push token it carries no `notification_id` at all (an empty one wiped the
/// server's token), and the send is given minutes, not the thirty seconds of a plain request.
class _Dio implements DioFactory {
  FormData? form;
  Options? options;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    form = data as FormData;
    this.options = options;
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: <String, dynamic>{'success': true, 'message': '', 'data': <String, dynamic>{'id': 7, 'name': 'Sara'}},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an update whose push token cannot be read sends no notification_id, and has a long send timeout', () async {
    final dio = _Dio();
    await ProfileRemotelyDataSource(dioFactory: dio).addInfo(params: const ProfileInfoParams(name: 'Sara', bio: 'hi'));

    final keys = dio.form!.fields.map((e) => e.key).toList();
    expect(keys, containsAll(['name', 'bio']));
    expect(keys, isNot(contains('notification_id')));
    expect(dio.options!.method, 'POST');
    expect(dio.options!.sendTimeout!.inSeconds, greaterThan(30));
  });

  test('a photo update keeps the same rules', () async {
    final dio = _Dio();
    final file = File('${Directory.systemTemp.path}/menna_upload_test.png')..writeAsBytesSync([1, 2, 3]);
    addTearDown(() => file.deleteSync());
    await ProfileRemotelyDataSource(dioFactory: dio).addInfo(params: ProfileInfoParams(name: 'Sara', image: file));

    expect(dio.form!.fields.map((e) => e.key), isNot(contains('notification_id')));
    expect(dio.form!.files.map((e) => e.key), contains('image'));
  });
}
