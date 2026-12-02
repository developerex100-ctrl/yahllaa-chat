import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The chat is built on Pusher Channels the official way and on nothing else: no Centrifugo word or concept, no timer asking the
/// server who is online, the channel names the server publishes on, and no half-working screen without Pusher.
void main() {
  const roots = [
    'lib/src/features/chats',
    'lib/src/features/messages',
    'lib/src/features/groups',
    'lib/src/features/channels',
  ];

  Iterable<File> dartFiles() sync* {
    for (final root in roots) {
      for (final e in Directory(root).listSync(recursive: true)) {
        if (e is File && e.path.endsWith('.dart')) yield e;
      }
    }
  }

  String read(String path) => File(path).readAsStringSync();

  test('no trace of Centrifugo in the chat, its messages and its groups', () {
    final hits = <String>[];
    for (final f in dartFiles()) {
      if (RegExp('centrifug', caseSensitive: false).hasMatch(f.readAsStringSync())) {
        hits.add(f.path);
      }
    }
    expect(hits, isEmpty);
  });

  test('the recovery cursor has no epoch (a Centrifugo idea with no Pusher twin)', () {
    final tables = read('lib/src/features/chats/data/local/tables/chat_tables.dart');
    final sync = read('lib/src/features/chats/data/engine/sync_engine.dart');
    expect(tables, isNot(contains('get epoch')));
    expect(sync, isNot(contains('recovered')));
    expect(sync, isNot(contains('hasEpochChanged')));
  });

  test('"online" comes from Pusher presence and the watchlist; only without Pusher a poll runs', () {
    final bloc = read(
        'lib/src/features/messages/presentation/messages/blocs/user_online/user_online_bloc.dart');
    expect(bloc, contains('presenceOf'));
    expect(bloc, contains('watchlist'));
    final pusherBranch = bloc.substring(bloc.indexOf('if (_pusherOn())'), bloc.indexOf('} else {', bloc.indexOf('if (_pusherOn())')));
    expect(pusherBranch, isNot(contains('Timer')));
    expect(pusherBranch, contains('_watchPresence'));
  });

  test('the conversation rides the encrypted pair channel and the presence channel', () {
    final client = read('lib/src/features/chats/data/engine/realtime_client.dart');
    expect(client, contains("'private-encrypted-chat.dm."));
    expect(client, contains("'presence-"));
    expect(client, isNot(contains("'private-chat.dm.")));
    expect(client, isNot(contains('update-conversation-list')));
    expect(client, contains("'chat-updated'"));
    expect(client, contains("'private-encrypted-\${kind == RoomType.channel ? 'channels' : 'groups'}.msg."));
    expect(client, contains("'client-typing'"));
    expect(client, isNot(contains('getGroupMessageBloc')));
  });

  test('without Pusher the chat tab is the unavailable page, never the chat', () {
    final tab = read('lib/src/features/chats/presentation/chats_nav_tab.dart');
    expect(tab, contains('RemoteAppConfig.realtimeListenable'));
    expect(tab, contains('ChatsUnavailablePage'));
  });
}
