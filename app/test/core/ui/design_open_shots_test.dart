import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/ui/ui.dart';

/// Not a regression test: a SCREENSHOT TOOL for the open design defects of the kit (selected last tab pill, 48dp mic/send,
/// preview line of a row). Does nothing unless DESIGN_OPEN_SHOTS_DIR is set; writes <name>_light.png / <name>_dark.png.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}


class _Screen extends StatefulWidget {
  const _Screen();
  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> with SingleTickerProviderStateMixin {
  late final TabController c = TabController(length: 5, vsync: this, initialIndex: 4);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TextEditingController();
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          AppTabsAppBar(
            onPage: true,
            controller: c,
            tabs: const [
              AppHeaderTab(label: 'الكل'),
              AppHeaderTab(label: 'غير مقروء', count: 3),
              AppHeaderTab(label: 'المجموعات'),
              AppHeaderTab(label: 'القنوات'),
              AppHeaderTab(label: 'الحالة', count: 12),
            ],
            actions: [AppHeaderAction(icon: Icons.more_vert, onPressed: () {}, semanticLabel: 'more')],
          ),
          const SizedBox(height: 8),
          AppListRow(icon: Icons.notifications_none, title: 'الإشعارات', subtitle: 'ليلى: هل وصلتم إلى القاعة؟', onTap: () {}),
          AppListRow(icon: Icons.lock_outline, title: 'الخصوصية', subtitle: 'مباراة اليوم الساعة التاسعة', onTap: () {}),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Align(alignment: AlignmentDirectional.centerEnd, child: AppRecordMicButton(held: false, dragOffset: Offset.zero)),
          ),
          AppRecordLockedPanel(
            elapsed: const Duration(seconds: 12),
            amplitudes: const [0.2, 0.6, 0.3, 0.8, 0.4, 0.7, 0.2],
            paused: false,
            onDelete: () {},
            onTogglePause: () {},
            onSend: () {},
            deleteLabel: 'حذف',
            pauseLabel: 'إيقاف مؤقت',
            resumeLabel: 'متابعة',
            sendLabel: 'إرسال',
          ),
          AppComposerBar(controller: t, hint: 'اكتب رسالة', onSend: () {}, onMic: () {}, onCamera: () {}, onAttach: () {}),
        ]),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['DESIGN_OPEN_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, String name, ThemeChoice look) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 700) * 2.75;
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
          builder: (ctx, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const _Screen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 1);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  testWidgets('shots', (tester) async {
    if (!enabled) return;
    await shoot(tester, 'kit_status_selected_light', ThemeChoice.light);
    await shoot(tester, 'kit_status_selected_dark', ThemeChoice.dark);
  });
}
