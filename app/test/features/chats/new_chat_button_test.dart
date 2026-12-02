import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/chats_more_menu.dart';
import 'package:general/src/features/layout/layout_looks.dart';
import 'package:general/src/features/themes/shell/shell_looks.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/new_chat_fab.dart';

void main() {
  testWidgets('the new-chat button says what it does (its semantic label, the kit button)', (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: Scaffold(floatingActionButton: NewChatFab())),
    ));
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.bySemanticsLabel('New chat'), findsOneWidget);
  });

  group('the chrome around the list decides', () {
    setUp(() {
      lookRegistry.clear();
      Places.clear();
      registerLayoutLooks();
      registerShellLooks();
      registerLayoutChromePlace();
      Look.reset();
    });

    tearDown(() {
      Look.reset();
      lookRegistry.clear();
      Places.clear();
    });

    test('the audio_social shell and the mico bar leave the floating button out; the classic bar and no look draw it', () {
      expect(chatsShowsNewChatButton(), isTrue);
      Look.apply({layoutShellPoint: shellAudioSocial});
      expect(chatsShowsNewChatButton(), isFalse);
      Look.apply({layoutBarPoint: barMico});
      expect(chatsShowsNewChatButton(), isFalse);
      Look.apply({layoutBarPoint: 'classic'});
      expect(chatsShowsNewChatButton(), isTrue);
      Look.apply({layoutShellPoint: shellKeepAlive});
      expect(chatsShowsNewChatButton(), isTrue);
    });

    testWidgets('without the floating button a chat starts from the list menu, and with it the menu does not repeat it', (tester) async {
      Future<void> openMenu() async {
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => const MaterialApp(home: Scaffold(body: ChatsMoreMenu())),
        ));
        await tester.tap(find.byKey(const ValueKey('chats_more_button')));
        await tester.pumpAndSettle();
      }

      Look.apply({layoutBarPoint: barMico});
      await openMenu();
      expect(find.text('New chat'), findsOneWidget, reason: 'the only way to start a chat from the list when the button is gone');

      Look.reset();
      await tester.pumpWidget(const SizedBox());
      await openMenu();
      expect(find.text('New chat'), findsNothing);
    });
  });
}
