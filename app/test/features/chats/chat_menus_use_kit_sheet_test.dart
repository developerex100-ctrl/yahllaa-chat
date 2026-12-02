// The three-dots menus of the chat are the kit's options sheet (as in the profile), not a Material pop-up.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  const files = [
    'lib/src/features/messages/presentation/messages/view/messages_page.dart',
    'lib/src/features/chats/presentation/chats/view/widgets/chats_more_menu.dart',
    'lib/src/features/groups/presentation/group_detail/view/group_view_screen.dart',
    'lib/src/features/channels/presentation/channel_detail/view/channel_view_screen.dart',
  ];

  test('no chat, conversation or group menu is a PopupMenuButton', () {
    for (final f in files) {
      expect(read(f), isNot(contains('PopupMenuButton')), reason: f);
      expect(read(f), contains('showAppOptionsSheet'), reason: f);
    }
  });

  test('the conversation sheet carries profile, block, report and delete, the dangerous ones marked', () {
    final src = read(files.first);
    final sheet = src.substring(src.indexOf('void _openChatOptions()'));
    for (final needle in ['viewProfile', 'block', 'report', 'delete']) {
      expect(sheet, contains('_ChatMenuAction.$needle'));
    }
    expect('danger: true'.allMatches(sheet.substring(0, sheet.indexOf('@override'))).length, 2);
  });
}
