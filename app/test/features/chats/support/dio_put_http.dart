import 'package:dio/dio.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/chats/data/engine/chat_http.dart';

/// The transport of the outbox worker in a test of editing: the route of an edit (`PUT`) goes to the fake server, which is a fake [DioFactory].
class DioPutHttp extends RealtimeHttp {
  DioPutHttp(this.dio);

  final DioFactory dio;

  @override
  Future<Response<dynamic>> get(String path) => throw UnimplementedError();

  /// The read receipt of an open conversation, a reaction or a deletion waits in the same outbox, in front of the edit: the fake server takes
  /// them, or the first of them that failed would stand in front of the edit and nothing would reach the route of the edit.
  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? headers}) async =>
      Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: const <String, dynamic>{});

  @override
  Future<Response<dynamic>> put(String path, {dynamic data, Map<String, dynamic>? headers}) => dio.put(path, data: data, headers: headers);
}
