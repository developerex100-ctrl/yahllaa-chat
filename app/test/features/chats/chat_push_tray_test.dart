
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/chat_push_routes.dart';
import 'package:general/src/features/chats/data/engine/chat_push_cleaner.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';

class _FakeTray implements ChatTray {
  _FakeTray(this.shown);
  final List<({int id, String? payload})> shown;
  final List<({int id, String? tag})> cancelled = [];

  @override
  Future<List<({int id, String? payload})>> active() async => List.of(shown);

  @override
  Future<void> cancel(int id, {String? tag}) async => cancelled.add((id: id, tag: tag));
}

String _push(int senderId) => jsonEncode({
      'user': {'user_id': senderId, 'name': 'Mona'},
      'tag': 'chat_user_$senderId',
    });

void main() {
  late ChatTray original;
  setUp(() => original = ChatPushCleaner.tray);
  tearDown(() {
    ChatPushCleaner.tray = original;
    InAppChatNotifier.instance.clearActive();
  });

  test('opening a conversation takes its alerts off the tray and leaves the others', () async {
    final tray = _FakeTray([
      (id: 11, payload: _push(7)),
      (id: 12, payload: _push(8)),
      (id: 13, payload: _push(7)),
      (id: 14, payload: null),
    ]);
    ChatPushCleaner.tray = tray;

    await ChatPushCleaner.clearForPeer(7);

    expect(tray.cancelled.first, (id: 0, tag: 'chat_user_7'));
    expect(tray.cancelled.map((c) => c.id).where((id) => id != 0), [11, 13]);
  });

  test('marking a conversation as the one on screen clears its alerts', () async {
    final tray = _FakeTray([(id: 21, payload: _push(7))]);
    ChatPushCleaner.tray = tray;

    InAppChatNotifier.instance.setActivePeer(7);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(tray.cancelled.map((c) => c.id), containsAll([0, 21]));
  });

  test('no alert is drawn for a message of the conversation the user is inside', () {
    ChatPushCleaner.tray = _FakeTray([]);
    final data = <String, dynamic>{'user': {'user_id': 7}};
    expect(directChatPushRoute.alreadyOnScreen!(data), isFalse);

    InAppChatNotifier.instance.setActivePeer(7);
    expect(directChatPushRoute.alreadyOnScreen!(data), isTrue);
    expect(directChatPushRoute.alreadyOnScreen!(<String, dynamic>{'user': {'user_id': 8}}), isFalse);
  });

  test('a tray that fails never breaks opening the chat', () async {
    ChatPushCleaner.tray = _ThrowingTray();
    await ChatPushCleaner.clearForPeer(7);
  });
}

class _ThrowingTray implements ChatTray {
  @override
  Future<List<({int id, String? payload})>> active() async => throw StateError('no plugin');

  @override
  Future<void> cancel(int id, {String? tag}) async => throw StateError('no plugin');
}
