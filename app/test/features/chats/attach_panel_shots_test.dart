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
import 'package:general/src/features/chats/common/link_preview_draft.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/group_chat/bloc/group_chat_bloc.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/widgets/group_composer.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';

/// Not a regression test: a SCREENSHOT TOOL for the group's attach panel with real fonts. Does nothing unless ATTACH_SURFACE_SHOTS is set.
class _GroupBloc extends Bloc<GroupChatEvent, GroupChatState> implements GroupChatBloc {
  _GroupBloc() : super(const GroupChatState(group: GroupEntity(id: 1, chatRoomId: 1)));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['ATTACH_SURFACE_SHOTS'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out!).createSync(recursive: true);
    await di.reset();
    di.registerSingleton<TextFieldBloc>(TextFieldBloc());
  });

  Future<void> shoot(WidgetTester tester, String name, ThemeChoice look, TextDirection dir) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 640) * 2.75;
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'AppFont', brightness: look == ThemeChoice.dark ? Brightness.dark : Brightness.light),
          builder: (ctx, w) => Directionality(textDirection: dir, child: w!),
          home: Scaffold(
            body: Column(children: [
              const Spacer(),
              GroupComposer(controller: TextEditingController(), linkDraft: LinkPreviewDraft(fetch: (_) async => null), group: const GroupEntity(id: 1, chatRoomId: 1), canPost: true, bloc: _GroupBloc(), onSend: () {}),
            ]),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('composer_attach')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 1);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  testWidgets('shots', (tester) async {
    if (!enabled) return;
    await shoot(tester, 'attach_group_light', ThemeChoice.light, TextDirection.ltr);
    await shoot(tester, 'attach_group_dark', ThemeChoice.dark, TextDirection.ltr);
    await shoot(tester, 'attach_group_dark_rtl', ThemeChoice.dark, TextDirection.rtl);
  });
}
