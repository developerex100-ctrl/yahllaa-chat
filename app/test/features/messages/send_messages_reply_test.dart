// The send of the private chat quotes the reply the event carries (taken when send was pressed), not what the app bar holds
// when the bloc gets to it: closing the page clears the app bar, and a send still waiting must keep its quote. And a send that
// finishes never closes the reply bar of another chat the person went to meanwhile.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/common/link_preview.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart' show MessageContentType;
import 'package:general/src/features/messages/messages.dart';

class _Repo implements ChatRepository {
  final replies = <int?>[];

  @override
  Future<RoomRef> ensureDmRoomResolved({required int serverRoomId, required int peerUserId, String? title, String? avatarUrl}) async =>
      const RoomRef(localId: 1, serverRoomId: 55);

  @override
  Future<SentMessage> send({
    required int roomLocalId,
    required int peerUserId,
    String? body,
    MessageContentType type = MessageContentType.text,
    String? replyToClientKey,
    int? replyToServerMessageId,
    String? mediaLocalRef,
    String? mediaRemoteRef,
    String? attachmentJson,
    String? duration,
    String? clientKey,
    LinkPreview? linkPreview,
    bool noLinkPreview = false,
  }) async {
    replies.add(replyToServerMessageId);
    return const SentMessage(clientKey: 'k', localId: 1);
  }

  @override
  Future<SentMessage> sendMedia({
    required int roomLocalId,
    required int peerUserId,
    required String localPath,
    required MessageContentType type,
    String? thumbLocalPath,
    String? duration,
    String? caption,
    int? replyToServerMessageId,
  }) async {
    replies.add(replyToServerMessageId);
    return const SentMessage(clientKey: 'm', localId: 2);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repo repo;
  late SendMessagesBloc bloc;

  setUp(() async {
    await di.reset();
    di.registerSingleton<ToggleAppBarBloc>(ToggleAppBarBloc());
    repo = _Repo();
    bloc = SendMessagesBloc(repo);
  });

  tearDown(() async {
    InAppChatNotifier.instance.clearActive();
    await bloc.close();
    await di.reset();
  });

  Future<void> sendAndWait(SendMessagesEvent event) async {
    bloc.add(event);
    await bloc.stream.firstWhere((s) => s.reqState.isLoaded || s.reqState.isError);
  }

  test('the quote of the event goes, though the app bar was cleared by the page closing', () async {
    expect(di<ToggleAppBarBloc>().state.replay, isNull, reason: 'the app bar holds no reply any more');
    await sendAndWait(const SendMessagesEvent(userId: '11', chatId: 55, messageId: '777', message: 'hi'));
    expect(repo.replies, [777]);
  });

  /// A reply picked in the chat that is open now.
  Future<void> pickReply(String id) async {
    final appBar = di<ToggleAppBarBloc>();
    appBar.add(SelectedMessagesEvent(messageId: id, senderId: '12', message: 'q', messageType: 'text'));
    await appBar.stream.firstWhere((s) => s.replay?.messageId == id);
  }

  /// The photo path emits no state when it succeeds: the handler is done once the queue has run.
  Future<void> sendPicked(String userId) async {
    bloc.add(SendPickedMediaEvent(userId: userId, chatId: 55, file: File('pic.jpg'), isVideo: false));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  test('a text send leaves the reply bar alone: the page closes its own at the press', () async {
    InAppChatNotifier.instance.setActivePeer(12);
    await pickReply('888');
    await sendAndWait(const SendMessagesEvent(userId: '11', chatId: 55, messageId: '777', message: 'hi'));
    await Future<void>.delayed(Duration.zero);
    expect(di<ToggleAppBarBloc>().state.replay?.messageId, '888', reason: 'the reply picked in the other chat stays');
  });

  test('a picked photo sent from a chat that is no longer open leaves the reply of the open chat', () async {
    InAppChatNotifier.instance.setActivePeer(12);
    await pickReply('888');
    await sendPicked('11');
    expect(repo.replies, hasLength(1), reason: 'the photo went');
    expect(di<ToggleAppBarBloc>().state.replay?.messageId, '888');
  });

  test('a picked photo sent from the open chat closes its reply bar', () async {
    InAppChatNotifier.instance.setActivePeer(11);
    await pickReply('888');
    await sendPicked('11');
    expect(repo.replies, [888], reason: 'the photo quotes the reply');
    expect(di<ToggleAppBarBloc>().state.replay, isNull);
  });

  test('no quote on the event: none goes', () async {
    await sendAndWait(const SendMessagesEvent(userId: '11', chatId: 55, messageId: null, message: 'hi'));
    expect(repo.replies, [null]);
  });
}
