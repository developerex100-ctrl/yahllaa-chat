import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  const pages = {
    'private': 'lib/src/features/messages/presentation/messages/view/messages_page.dart',
    'selection': 'lib/src/features/messages/presentation/messages/view/components/app_bar/selected_app_bar_body.dart',
    'private header': 'lib/src/features/messages/presentation/messages/view/components/app_bar/normal_app_bar_body.dart',
    'group': 'lib/src/features/groups/presentation/group_chat/view/group_chat_screen.dart',
    'channel': 'lib/src/features/channels/presentation/channel_chat/view/channel_chat_screen.dart',
  };

  test('every conversation header, selection mode included, is the kit header and not the old app bar', () {
    for (final e in pages.entries) {
      final s = _src(e.value);
      expect(s.contains('AppBarWidget('), isFalse, reason: '${e.key} still builds the old AppBarWidget');
    }
    for (final k in ['selection', 'private header', 'group', 'channel']) {
      expect(_src(pages[k]!).contains('AppConversationHeader('), isTrue, reason: '$k is not on AppConversationHeader');
    }
  });
}
