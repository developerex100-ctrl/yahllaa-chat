
import 'package:dartz/dartz.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/features/layout/notifications/system_messages_source.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/features/layout/notifications/system_chat_model.dart';
import 'package:general/src/features/layout/notifications/notifications_data.dart';
import 'package:general/src/features/layout/notifications/get_system_chat_uc.dart';
import 'package:general/src/features/layout/notifications/bloc/system_chat_bloc.dart';
import 'package:general/src/features/layout/notifications/system_messages_source_impl.dart';
import 'package:general/src/features/layout/notifications/system_official_param.dart';

class _Repo implements NotificationsRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Uc extends GetSystemChatUC {
  _Uc() : super(_Repo());

  @override
  ResultFuture<BaseResponse<List<SystemAndOfficialMessagesModel>>> call(
      SystemOfficialParam params) async {
    return Right(BaseResponse(success: true, message: '', data: const [
      SystemAndOfficialMessagesModel(
        title: 'Welcome gift',
        img: 'i.png',
        content: '',
        url: '',
        created: '2026-10-12',
        updated: '',
        id: 1,
        userId: 2,
        type: 1,
        fromUserId: 9,
      ),
    ]));
  }
}

NotificationsRepository _noRepo() => throw UnimplementedError('not used in these tests');

void main() {
  tearDown(SystemMessagesSources.clear);

  test('the chats source turns the bloc state into snapshot lines', () async {
    final bloc = GetSystemChatBloc(getSystemChatUC: _Uc());
    final source = InboxSystemMessages(() => bloc, _noRepo);
    expect(source.isLoaded, isFalse);
    source.load(showLoading: false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(source.isLoaded, isTrue);
    expect(source.snapshot.value.state, RequestState.loaded);
    expect(source.snapshot.value.lines, const [
      SystemMessageLine(
          id: 1, title: 'Welcome gift', created: '2026-10-12', img: 'i.png', fromUserId: 9),
    ]);
  });

  test('load(showLoading:false) sends the system event with isLoading:false', () async {
    final bloc = GetSystemChatBloc(getSystemChatUC: _Uc());
    final seen = <Object>[];
    final sub = bloc.stream.listen((_) {});
    final source = InboxSystemMessages(() => bloc, _noRepo);
    final spy = _SpyBloc(seen);
    InboxSystemMessages(() => spy, _noRepo).load(showLoading: false);
    expect(seen, [const GetSystemChatEvent(isLoading: false)]);
    await sub.cancel();
    expect(source, isNotNull);
  });

}

class _SpyBloc extends GetSystemChatBloc {
  _SpyBloc(this.seen) : super(getSystemChatUC: _Uc());
  final List<Object> seen;

  @override
  void add(SystemChatEvents event) => seen.add(event);
}
