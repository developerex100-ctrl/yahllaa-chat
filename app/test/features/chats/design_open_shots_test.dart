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
import 'package:general/src/features/chat_stories/data/stories_api.dart';
import 'package:general/src/features/chat_stories/data/story_models.dart';
import 'package:general/src/features/chat_stories/presentation/status_page.dart';
import 'package:general/src/features/chat_stories/presentation/stories_cubit.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/new_chat_fab.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

/// Not a regression test: a SCREENSHOT TOOL for the chats floating button (new chat) and the status tab (add status,
/// the plus on "my status", the muted person) with real fonts. Does nothing unless DESIGN_OPEN_SHOTS is set.
String _recent() => DateTime.now().toUtc().subtract(const Duration(hours: 2)).toIso8601String();

Map<String, dynamic> _story(int id, int userId, {bool mine = false}) => {
  'id': id,
  'user_id': userId,
  'type': 'text',
  'media_url': null,
  'thumb_url': null,
  'text': 'صباح الخير',
  'caption': null,
  'background': 'primary',
  'duration': null,
  'created_at': _recent(),
  'expires_at': '2099-11-03T10:00:00Z',
  'seen': mine,
  'mine': mine,
};

Map<String, dynamic> _person(int id, String name, {int unseen = 1, bool muted = false}) => {
  'user': {'id': id, 'uid': 'u$id', 'name': name, 'avatar': null},
  'unseen': unseen,
  'count': 1,
  'latest_at': _recent(),
  'muted': muted,
  'latest': _story(id * 10, id),
};

class _Api implements StoriesApi {
  @override
  Future<StoryTray> tray() async => StoryTray.fromJson({
    'mine': null,
    'recent': [_person(7, 'سارة أحمد')],
    'viewed': [_person(8, 'عمر خالد', unseen: 0)],
    'muted': [_person(9, 'نور محمد', muted: true)],
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['DESIGN_OPEN_SHOTS'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await initializeDateFormatting('ar');
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out!).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, String name, ThemeChoice look, Widget Function() home, {bool status = false}) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 640) * 2.75;
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final cubit = StoriesCubit(_Api());
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(fontFamily: 'AppFont', brightness: look == ThemeChoice.dark ? Brightness.dark : Brightness.light),
                builder: (ctx, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
                home: Scaffold(
                  backgroundColor: AppRole.surface,
                  body: status ? StatusPage(cubit: cubit) : const SizedBox.expand(),
                  floatingActionButton: home(),
                ),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 1);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
    await cubit.close();
  }

  // The test engine paints a shadow as a hard black outline unless debugDisableShadows is off; a phone paints it soft.
  testWidgets('shots', (tester) async {
    if (!enabled) return;
    debugDisableShadows = false;
    try {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        final n = look == ThemeChoice.dark ? 'dark' : 'light';
        await shoot(tester, 'fab_new_chat_$n', look, () => const NewChatFab());
        await shoot(tester, 'status_tab_$n', look, () => const AddStatusFab(), status: true);
      }
    } finally {
      debugDisableShadows = true;
    }
  });
}
