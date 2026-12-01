import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:shimmer/shimmer.dart';

/// Not a regression test: a SCREENSHOT TOOL for three things of the kit, rendered with LightTheme.theme in the light and the dark look:
/// the settings list with rows that carry a value (`AppListRow.value`, English and Arabic), the skeleton on a card (`AppSkeleton`), and the
/// ID line with the colour a caller gives in its `textStyle` (`PublicIdView`). Does nothing unless KIT_ROW_SHOTS_DIR is set; writes
/// <KIT_ROW_SHOTS_TAG>_row_en_light.png, _row_en_dark.png, _row_ar_light.png, _row_ar_dark.png, _skeleton_{en,ar}_{light,dark}.png and
/// _id_{light,dark}.png (tag: before / after the fix), and beside each a .txt with the numbers measured on the screen.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

class _AccountScreen extends StatelessWidget {
  const _AccountScreen({required this.ar, required this.loading});

  final bool ar;
  final bool loading;

  String t(String en, String arabic) => ar ? arabic : en;

  Widget _skeletonRow() => Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.lg.w, vertical: AppSpace.md.h),
        child: Row(children: [
          const AppSkeleton.circle(size: AppSize.icon),
          SizedBox(width: AppSpace.md.w),
          const Expanded(child: AppSkeleton(height: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      appBar: AppBarWidget(title: t('Account Settings', 'إعدادات الحساب')),
      body: ListView(padding: EdgeInsets.all(AppSpace.lg.w), children: [
        AppSection(title: t('Your account is linked to', 'حسابك مرتبط بـ'), children: [
          if (loading) _skeletonRow() else ...[
            AppListRow(icon: Icons.mail_outline, title: t('Email', 'البريد الإلكتروني'), value: 'ta•••@example.com', chevron: false),
            AppListRow(icon: Icons.phone, title: t('Phone number', 'رقم الهاتف'), value: '\u200E+20•••••••78', chevron: false),
          ],
        ]),
        SizedBox(height: AppSpace.lg.h),
        if (loading)
          AppSection(children: [_skeletonRow(), _skeletonRow()])
        else
          AppSection(children: [
            AppListRow(icon: Icons.lock_outline, title: t('Change password', 'تغيير كلمة المرور'), onTap: () {}),
            AppListRow(icon: Icons.smartphone, title: t('Change phone number', 'تغيير رقم الهاتف'), onTap: () {}),
          ]),
        SizedBox(height: AppSpace.lg.h),
        AppSection(title: t('Preferences', 'التفضيلات'), children: [
          AppListRow(icon: Icons.palette_outlined, title: t('Appearance', 'المظهر'), value: t('Light', 'فاتح'), onTap: () {}),
          AppListRow(icon: Icons.language, title: t('Language settings', 'إعدادات اللغة'), value: t('English', 'العربية'), onTap: () {}),
          AppListRow(icon: Icons.notifications_none, title: t('Notification settings', 'إعدادات الإشعارات'), onTap: () {}),
        ]),
      ]),
    );
  }
}

class _IdScreen extends StatelessWidget {
  const _IdScreen();

  Widget _line(BuildContext context, String caption, PublicIdView id) => Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.lg.w, vertical: AppSpace.md.h),
        child: Row(children: [
          Expanded(child: Text(caption, style: context.bodyMedium.size(12).colorExt(AppRole.textSecondary))),
          id,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final body = context.bodyMedium;
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      body: SafeArea(
        child: ListView(padding: EdgeInsets.all(AppSpace.lg.w), children: [
          AppSection(title: 'PublicIdView', children: [
            _line(context, 'no style (the default)', const PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end)),
            _line(context, "textStyle colour = textPrimary", PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end, textStyle: body.size(12).colorExt(AppRole.textPrimary))),
            _line(context, "textStyle colour = accent text", PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end, textStyle: body.size(12).colorExt(AppRole.accentText))),
            _line(context, "textStyle colour = textPrimary 70%", PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end, textStyle: body.size(12).colorExt(AppRole.textPrimary.withValues(alpha: 0.7)))),
            _line(context, "textStyle colour = danger text", PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end, textStyle: body.size(12).colorExt(AppRole.dangerText))),
            _line(context, "textStyle with no colour (size only)", PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end, textStyle: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w500))),
            _line(context, "plainColor = success text, wins over the style", PublicIdView(value: '1234567', animate: false, mainAxisAlignment: MainAxisAlignment.end, textStyle: body.size(12).colorExt(AppRole.accentText), plainColor: AppRole.successText)),
          ]),
        ]),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['KIT_ROW_SHOTS_DIR'];
  final tag = Platform.environment['KIT_ROW_SHOTS_TAG'] ?? 'shot';
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  Future<void> shoot(
    WidgetTester tester, {
    required Widget screen,
    required bool rtl,
    required ThemeChoice look,
    required String name,
    required Size size,
    String Function()? numbers,
  }) async {
    addTearDown(() => AppThemeMode.setForTest(null));
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LightTheme.theme,
          builder: (ctx, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
          home: screen,
        ),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    final file = '$out/${tag}_${name}_${look == ThemeChoice.dark ? 'dark' : 'light'}';
    final text = numbers?.call();
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$file.png').writeAsBytesSync(bytes.buffer.asUint8List());
      if (text != null) File('$file.txt').writeAsStringSync(text);
    });
  }

  // The design's own proportions (375 x 812), so ScreenUtil scales width and height alike and a circle stays a circle.
  const accountSize = Size(390, 844);

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final ar in [false, true]) {
      final lang = ar ? 'ar' : 'en';
      testWidgets('shot: settings rows with a value, $lang, ${look.name}', (tester) async {
        if (!enabled) return;
        await shoot(
          tester,
          screen: _AccountScreen(ar: ar, loading: false),
          rtl: ar,
          look: look,
          name: 'row_$lang',
          size: accountSize,
          numbers: () {
            final lines = <String>[];
            for (final title in ar ? ['رقم الهاتف', 'إعدادات اللغة', 'المظهر'] : ['Phone number', 'Language settings', 'Appearance']) {
              final size = tester.getSize(find.text(title));
              lines.add('title "$title": ${size.width.toStringAsFixed(1)} x ${size.height.toStringAsFixed(1)}');
            }
            return '${lines.join('\n')}\n';
          },
        );
      });

      testWidgets('shot: skeleton on cards, $lang, ${look.name}', (tester) async {
        if (!enabled) return;
        await shoot(
          tester,
          screen: _AccountScreen(ar: ar, loading: true),
          rtl: ar,
          look: look,
          name: 'skeleton_$lang',
          size: accountSize,
          numbers: () {
            final colors = (tester.widget<Shimmer>(find.byType(Shimmer).first).gradient as LinearGradient).colors;
            final card = AppRole.surface;
            final page = ColorManager.scaffoldBg;
            String line(String name, Color c) {
              final onCard = Color.alphaBlend(c, card);
              final onPage = Color.alphaBlend(c, page);
              return '$name ${_hex(c)}: over the card ${_hex(onCard)} = ${ColorManager.contrastRatio(onCard, card).toStringAsFixed(2)}:1, '
                  'over the page ${_hex(onPage)} = ${ColorManager.contrastRatio(onPage, page).toStringAsFixed(2)}:1';
            }
            final lines = ['card=${_hex(card)} page=${_hex(page)}', line('base', colors.first), line('highlight', colors[2])];
            return '${lines.join('\n')}\n';
          },
        );
      });
    }

    testWidgets('shot: ID line colours, ${look.name}', (tester) async {
      if (!enabled) return;
      await shoot(
        tester,
        screen: const _IdScreen(),
        rtl: false,
        look: look,
        name: 'id',
        size: const Size(390, 420),
        numbers: () {
          final lines = <String>[];
          for (final t in tester.widgetList<Text>(find.textContaining('ID: '))) {
            lines.add('ID line colour ${_hex(t.style!.color!)}');
          }
          return '${lines.join('\n')}\n';
        },
      );
    });
  }
}
