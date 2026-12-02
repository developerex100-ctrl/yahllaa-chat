import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/chats.dart';
import 'package:general/src/features/chats/domain/repository/chats_repository.dart';

class _Repo extends Fake implements ChatsRepository {
  _Repo(this._answer);

  final Future<BaseResponse<DeleteChatModel>> Function() _answer;

  @override
  ResultFuture<BaseResponse<DeleteChatModel>> deleteChat({required int userId}) => execute(_answer);
}

DioException _notFound() => DioException(
      requestOptions: RequestOptions(path: '/Chat-room/7'),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: '/Chat-room/7'),
        statusCode: 404,
        data: {'status': 404, 'message': 'المحادثة غير موجودة'},
      ),
    );

void main() {
  test('a 404 on the delete ends in the error state with the server sentence, never in loading', () async {
    final bloc = DeleteChatBloc(deleteChatUseCase: DeleteChatUC(_Repo(() async => throw _notFound())));
    expect(bloc.state.reqState, RequestState.loading, reason: 'the state before the answer');

    bloc.add(DeleteChatEvent(userId: 7));
    await bloc.stream.firstWhere((s) => s.reqState != RequestState.loading).timeout(const Duration(seconds: 2));

    expect(bloc.state.reqState, RequestState.error);
    expect(NetworkExceptions.getErrorMessage(bloc.state.errorMsg!), 'المحادثة غير موجودة');
    await bloc.close();
  });

  test('a 200 ends in loaded', () async {
    final bloc = DeleteChatBloc(
      deleteChatUseCase: DeleteChatUC(_Repo(() async => BaseResponse<DeleteChatModel>(success: true, message: 'Chat Deleted', data: null))),
    );

    bloc.add(DeleteChatEvent(userId: 7));
    await bloc.stream.firstWhere((s) => s.reqState != RequestState.loading).timeout(const Duration(seconds: 2));

    expect(bloc.state.reqState, RequestState.loaded);
    await bloc.close();
  });
}
