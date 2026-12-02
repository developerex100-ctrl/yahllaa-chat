import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/nav_tab.dart';
import 'package:general/src/features/layout/view/base_nav_tabs.dart';
import 'package:general/src/features/layout/view/nav_tab_shell.dart';
import 'package:general/src/features/room/presentation/home/room_home_nav_tab.dart';

void main() {
  setUp(navTabs.clear);
  tearDown(navTabs.clear);

  test('the rooms tab comes before the profile tab; the shell opens on it and back returns to it', () {
    navTabs.register(profileNavTab);
    navTabs.register(roomHomeNavTab);
    final shell = NavTabShell();
    expect(shell.tabs.map((t) => t.id), [roomHomeNavTabId, profileNavTabId]);
    expect(shell.start('chat').id, roomHomeNavTabId);
    shell.moveTo(profileNavTabId);
    expect(shell.back(), isFalse);
    expect(shell.activeId, roomHomeNavTabId);
  });
}
