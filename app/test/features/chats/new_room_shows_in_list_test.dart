import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:get_it/get_it.dart';

class _Repo extends Fake implements ChatRepository {
  int refreshed = 0;
  @override
  Future<int> refreshRooms() async => ++refreshed;
}

void main() {
  tearDown(() async => GetIt.I.reset());

  test('refreshChatRooms asks the server for the rooms now, so a new room has its row', () async {
    final repo = _Repo();
    GetIt.I.registerSingleton<ChatRepository>(repo);
    await refreshChatRooms();
    expect(repo.refreshed, 1);
  });

  test('with no chat repository registered it does nothing and does not throw', () async {
    await refreshChatRooms();
  });

  test('a created group or channel refreshes the chat list the moment creation succeeds', () {
    for (final f in [
      'lib/src/features/groups/presentation/create_group/view/create_group_screen.dart',
      'lib/src/features/channels/presentation/create_channel/view/create_channel_screen.dart',
    ]) {
      final s = File(f).readAsStringSync();
      final success = s.indexOf('AppToast.success');
      // the group screen leaves by popUntil + opening the new group, the channel screen by pop(true)
      final pop = s.contains('Navigator.pop(context, true)') ? s.indexOf('Navigator.pop(context, true)') : s.indexOf('popUntil');
      final call = s.indexOf('refreshChatRooms()');
      expect(call, greaterThan(success), reason: f);
      expect(call, lessThan(pop), reason: f);
    }
  });

  test('joining a group by its link or following a channel from its preview refreshes the chat list too', () {
    for (final f in [
      'lib/src/features/groups/presentation/invite_sheet/group_invite_sheet.dart',
      'lib/src/features/channels/presentation/channel_preview/view/channel_preview_screen.dart',
    ]) {
      expect(File(f).readAsStringSync(), contains('refreshChatRooms()'), reason: f);
    }
  });
}
