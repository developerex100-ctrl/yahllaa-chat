import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/ui/ui.dart';

/// Not a regression test: a SCREENSHOT TOOL. Does nothing unless SIX_SHOTS_DIR is set. SIX_ROLES_DIR holds
/// one `<identity>.json` per identity ({light:{57 roles}, dark:{57 roles}}), computed by the server's PanelPalette.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['SIX_SHOTS_DIR'];
  final rolesDir = Platform.environment['SIX_ROLES_DIR'];
  final enabled = out != null && out.isNotEmpty && rolesDir != null;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  final screens = <String, Widget Function()>{
    'chat_list': () => AppScaffold(
          title: 'Chats',
          body: Column(children: [
            const AppTabPills(tabs: [
              AppHeaderTab(label: 'All'),
              AppHeaderTab(label: 'Unread', count: 3),
              AppHeaderTab(label: 'Groups'),
              AppHeaderTab(label: 'Channels'),
            ]),
            for (final n in ['Mona', 'Omar', 'Layla', 'Karim', 'Sara'])
              AppUserRow(name: n, trailing: n == 'Omar' || n == 'Sara' ? AppCountDot(count: n == 'Omar' ? 4 : 12) : null),
          ]),
        ),
    'conversation': () => Scaffold(
          appBar: const AppConversationHeader(title: 'Mona', subtitle: 'online'),
          body: Column(children: [
            const SizedBox(height: 12),
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: AppMessageShell(mine: false, time: '10:28', child: const Text('Hi, are you there?'))),
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: AppMessageShell(mine: true, time: '10:29', status: AppMessageStatus.delivered, child: const Text('Yes, one minute'))),
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: AppMessageShell(mine: true, time: '10:30', status: AppMessageStatus.read, child: const Text('Seen'))),
            const Spacer(),
            AppComposerBar(controller: TextEditingController(), hint: 'Message', onSend: () {}, onMic: () {}, onCamera: () {}, onAttach: () {}),
          ]),
        ),
    'profile': () => AppScaffold(
          title: 'Profile',
          body: ListView(children: [
            const AppProfileHeader(name: 'Mona Ali'),
            AppListRow(title: 'Edit profile', icon: Icons.person_outline),
            AppListRow(title: 'Notifications', icon: Icons.notifications_none, switchValue: true, onSwitch: (_) {}),
            AppListRow(title: 'Language', icon: Icons.language, value: 'English'),
            AppListRow(title: 'Log out', icon: Icons.logout, danger: true),
          ]),
        ),
    'kit': () => AppScaffold(
          title: 'Kit',
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ListView(children: [
              AppButton(label: 'Primary', onPressed: () {}),
              const SizedBox(height: 8),
              AppButton(label: 'Secondary', variant: AppButtonVariant.secondary, onPressed: () {}),
              const SizedBox(height: 8),
              AppButton(label: 'Ghost', variant: AppButtonVariant.ghost, onPressed: () {}),
              const SizedBox(height: 8),
              AppButton(label: 'Danger', variant: AppButtonVariant.danger, onPressed: () {}),
              const SizedBox(height: 8),
              const AppButton(label: 'Disabled', onPressed: null),
              const SizedBox(height: 16),
              const AppTextField(label: 'Name', hint: 'Your name'),
              const SizedBox(height: 8),
              const AppTextField(label: 'Email', hint: 'name@mail.com', errorText: 'Not a valid email'),
              const SizedBox(height: 8),
              const AppTextField(label: 'Password', hint: 'Password', isPassword: true),
            ]),
          ),
        ),
  };

  for (final id in ['default', 'red', 'yellow_cream']) {
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      for (final s in screens.entries) {
        final name = '${id}_${look == ThemeChoice.dark ? 'dark' : 'light'}_${s.key}';
        testWidgets(name, (tester) async {
          if (!enabled) return;
          final roles = jsonDecode(File('$rolesDir/$id.json').readAsStringSync()) as Map<String, dynamic>;
          PanelColors.install({'version': id, 'light': roles['light'], 'dark': roles['dark']});
          AppThemeMode.setForTest(look);
          addTearDown(() => AppThemeMode.setForTest(null));
          tester.view.physicalSize = const Size(375, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: LightTheme.theme,
                home: s.value(),
              ),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 2);
            final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
            File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
          });
        });
      }
    }
  }
}
