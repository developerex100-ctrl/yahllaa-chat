import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

/// Not a regression test: a SCREENSHOT TOOL for the kit round of 2026-11-04, in the design's standard: the real theme (LightTheme.theme), a 400-dp-wide
/// screen, shadows on, device pixel ratio 2.75. Does nothing unless KIT_ROUND_SHOTS_DIR is set; writes <section>_<KIT_ROUND_SHOTS_TAG>_<look>[_<identity>].png
/// (tag: before / after). It uses only what the kit had before this round, so the same file runs on the old code and on the new. Every shot is a whole
/// screen of the device (the scale of a size, `.w` and `.h`, is the screen's): the part that matters is at the top, and it is cropped after. The
/// picture is 2.75 pixels to a dp, as a phone's is (1100 x 2475 for the 400 x 900 screen).
///
///  * fields: the idle and the focused field of the theme, and the kit field, on a card and on the page, one shot for each of the eight identities the
///    panel computes (the panel's roles are global, so one identity a shot) in both looks;
///  * borderless: the four callers that ask for `border: InputBorder.none` (the live title, the PK search, the room and the live message boxes);
///  * dialog: the text buttons of a dialog, and the kit dialog;
///  * button: a focused AppButton, and the caret of the composer;
///  * skeleton: the avatar placeholder and its lines on a card, on a 400x900 and on a 360x640 screen;
///  * rows: the settings rows that carry a value, in English.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

Map<String, Map<String, Object?>> _identities() {
  final raw = jsonDecode(File('test/core/ui/fixtures/identities.json').readAsStringSync()) as Map<String, Object?>;
  return {for (final e in raw.entries) e.key: e.value! as Map<String, Object?>};
}

const _standard = Size(400, 900);

void main() {
  final out = Platform.environment['KIT_ROUND_SHOTS_DIR'];
  final tag = Platform.environment['KIT_ROUND_SHOTS_TAG'] ?? 'shot';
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
    WidgetTester tester,
    String name,
    Widget Function() screen, {
    required ThemeChoice look,
    String? identity,
    Size size = _standard,
    Future<void> Function()? settle,
    bool waitForBlink = true,
  }) async {
    // The test engine paints a shadow as a hard outline unless debugDisableShadows is off; a phone paints it soft. The binding wants the variable back
    // as it was when the test ends, so it is off for a shot and on again after it.
    debugDisableShadows = false;
    try {
      addTearDown(() => AppThemeMode.setForTest(null));
      if (identity != null) {
        final roles = _identities()[identity]!;
        PanelColors.install({'light': roles['light'], 'dark': roles['dark']});
      }
      AppThemeMode.setForTest(look);
      tester.view.physicalSize = size * 2.75;
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: LightTheme.theme,
            home: screen(),
          ),
        ),
      ));
      await tester.pump();
      if (settle != null) await settle();
      // A field that takes focus draws its ring through an animation that starts at the frame after the one that gave it focus, and lasts 167 ms: two
      // frames, 20 ms and 250 ms on, paint it in full, and the caret (it blinks every 500 ms) is still on. 
      if (waitForBlink) {
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2.75);
        final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
        File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDisableShadows = true;
    }
  }

  Widget page(Widget body, {EdgeInsets padding = const EdgeInsets.all(16)}) => Scaffold(
        backgroundColor: ColorManager.scaffoldBg,
        body: SafeArea(child: Padding(padding: padding, child: body)),
      );

  Widget card(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppRole.surface, borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget caption(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(text, style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
      );

  testWidgets('fields', (tester) async {
    if (!enabled) return;
    final node = FocusNode();
    addTearDown(node.dispose);
    for (final identity in _identities().keys) {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        await shoot(
          tester,
          'fields_${tag}_${look.name}_$identity',
          () => Builder(
            builder: (context) => page(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$identity, ${look.name}: on the page', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
                const SizedBox(height: 6),
                const TextField(decoration: InputDecoration(hintText: 'Invite code')),
                const SizedBox(height: 14),
                card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('on a card: idle', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
                  const SizedBox(height: 6),
                  const TextField(decoration: InputDecoration(hintText: 'Invite code')),
                  caption(context, 'on a card: focused'),
                  TextField(focusNode: node, decoration: const InputDecoration(hintText: 'Invite code')),
                  caption(context, 'the kit field: idle'),
                  const AppTextField(hint: 'Display name'),
                ])),
              ]),
            ),
          ),
          look: look,
          identity: identity,
          settle: () async {
            node.requestFocus();
            await tester.pump();
          },
        );
        node.unfocus();
      }
    }
  });

  testWidgets('borderless', (tester) async {
    if (!enabled) return;
    final nodes = List.generate(4, (_) => FocusNode());
    addTearDown(() {
      for (final n in nodes) {
        n.dispose();
      }
    });

    Widget callers(BuildContext context) {
      final backdrop = BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.indigo.shade900, Colors.black87]),
      );
      return Scaffold(
        backgroundColor: ColorManager.scaffoldBg,
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('1. live title: on a black 55% card over the camera', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: backdrop,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Container(width: 56, height: 56, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppTextField.styled(
                      'Add a title to your live',
                      focusNode: nodes[0],
                      cursorColor: Colors.amber,
                      maxLength: 60,
                      textColor: Colors.white,
                      hintStyle: context.bodyMedium.colorExt(Colors.white54),
                      border: InputBorder.none,
                      isTappedOutside: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ]),
              ),
            ),
            Text('2. PK search: in a capsule of its own', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: backdrop,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  Icon(Icons.search, color: Colors.white.withValues(alpha: 0.5), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppTextField.styled(
                      'Search by ID',
                      focusNode: nodes[1],
                      textColor: Colors.white,
                      cursorColor: Colors.pinkAccent,
                      border: InputBorder.none,
                      isTappedOutside: false,
                      contentPadding: EdgeInsets.zero,
                      hintStyle: context.bodyMedium.colorExt(Colors.white.withValues(alpha: 0.4)),
                    ),
                  ),
                ]),
              ),
            ),
            Text('3. room message box: a white box with rounded corners, the field fills it', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: backdrop,
              child: Container(
                constraints: BoxConstraints(minHeight: 78.h, maxHeight: 180.h),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.lg.r)),
                child: AppTextField.styled(
                  'Say something',
                  focusNode: nodes[2],
                  keyboardType: TextInputType.multiline,
                  minLines: 1,
                  maxLines: 6,
                  maxLength: 199,
                  showMaxLength: true,
                  textColor: Colors.black87,
                  textSize: 16.sp,
                  hintStyle: TextStyle(color: Colors.black45, fontSize: 16.sp),
                  contentPadding: EdgeInsets.only(left: AppSpace.sm.w, right: AppSpace.sm.w, bottom: AppSpace.xs.h),
                  border: InputBorder.none,
                  fillColor: Colors.white,
                ),
              ),
            ),
            Text('4. live message box: the same, with a counter under the field', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: backdrop,
              child: Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.lg.r)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: AppTextField.styled(
                      'Say something',
                      focusNode: nodes[3],
                      isTappedOutside: false,
                      keyboardType: TextInputType.multiline,
                      minLines: 1,
                      maxLines: 6,
                      textColor: Colors.black87,
                      textSize: 16.sp,
                      hintStyle: TextStyle(color: Colors.black45, fontSize: 16.sp),
                      contentPadding: EdgeInsets.only(left: AppSpace.md.w, right: AppSpace.md.w, bottom: AppSpace.xs.h),
                      border: InputBorder.none,
                      fillColor: Colors.white,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: AppSpace.md.w),
                    child: const Align(alignment: AlignmentDirectional.centerEnd, child: Text('0 / 100', style: TextStyle(color: Colors.black45, fontSize: 12))),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      );
    }

    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      await shoot(tester, 'borderless_${tag}_${look.name}_idle', () => Builder(builder: callers), look: look, waitForBlink: false);
      for (var i = 0; i < nodes.length; i++) {
        await shoot(
          tester,
          'borderless_${tag}_${look.name}_focus${i + 1}',
          () => Builder(builder: callers),
          look: look,
          settle: () async {
            nodes[i].requestFocus();
            await tester.pump();
          },
        );
      }
    }
  });

  testWidgets('dialog', (tester) async {
    if (!enabled) return;
    for (final identity in ['yellow_cream', 'pastel', 'white', 'default']) {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        await shoot(
          tester,
          'dialog_${tag}_${look.name}_$identity',
          () => Scaffold(
            backgroundColor: ColorManager.scaffoldBg,
            body: Align(
              alignment: Alignment.topCenter,
              child: Dialog(
                backgroundColor: AppRole.surface,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$identity, ${look.name}', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
                    const SizedBox(height: 8),
                    Text('Leave this group?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppRole.textPrimary)),
                    const SizedBox(height: 8),
                    Text('You will not receive its messages any more.', style: TextStyle(fontSize: 14, color: AppRole.textSecondary)),
                    const SizedBox(height: 16),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton(onPressed: () {}, child: const Text('Cancel')),
                      TextButton(onPressed: () {}, child: const Text('Leave')),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
          look: look,
          identity: identity,
        );
      }
    }
  });

  testWidgets('button and caret', (tester) async {
    if (!enabled) return;
    final node = FocusNode();
    final composerNode = FocusNode();
    addTearDown(() {
      node.dispose();
      composerNode.dispose();
    });
    for (final identity in ['yellow_cream', 'pastel', 'white', 'default']) {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        await shoot(
          tester,
          'button_${tag}_${look.name}_$identity',
          () => page(card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$identity, ${look.name}: a button that has focus', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
                const SizedBox(height: 14),
                AppButton(label: 'Continue', onPressed: () {}),
                const SizedBox(height: 14),
                AppButton(label: 'Not now', variant: AppButtonVariant.secondary, onPressed: () {}),
              ]))),
          look: look,
          identity: identity,
          settle: () async {
            // Focus goes to the first thing that can take it: the primary button.
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
          },
        );
        await shoot(
          tester,
          'caret_${tag}_${look.name}_$identity',
          () => Scaffold(
            backgroundColor: ColorManager.scaffoldBg,
            body: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$identity, ${look.name}: the caret of the composer', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
                  const SizedBox(height: 8),
                  Container(
                    color: AppRole.surface,
                    child: AppComposerBar(controller: TextEditingController(text: 'Hello'), focusNode: composerNode),
                  ),
                ]),
              ),
            ),
          ),
          look: look,
          identity: identity,
          settle: () async {
            composerNode.requestFocus();
            await tester.pump();
          },
        );
        composerNode.unfocus();
      }
    }
  });

  testWidgets('skeleton', (tester) async {
    if (!enabled) return;
    Widget row(double avatar) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            AppSkeleton.circle(size: avatar),
            const SizedBox(width: 12),
            const Expanded(child: AppSkeleton(height: 14)),
          ]),
        );
    for (final size in const [Size(400, 900), Size(360, 640)]) {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        await shoot(
          tester,
          'skeleton_${tag}_${look.name}_${size.width.toInt()}x${size.height.toInt()}',
          () => page(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${size.width.toInt()} x ${size.height.toInt()}, ${look.name}: avatar placeholders (24, 40, 56 dp) on a card', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
                const SizedBox(height: 10),
                card(Column(children: [row(24), row(40), row(56)])),
              ])),
          look: look,
          size: size,
          waitForBlink: false,
        );
      }
    }
  });

  testWidgets('rows', (tester) async {
    if (!enabled) return;
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      await shoot(
        tester,
        'rows_${tag}_${look.name}',
        () => Scaffold(
          backgroundColor: ColorManager.scaffoldBg,
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              const AppSection(title: 'Your account', children: [
                AppListRow(icon: Icons.mail_outline, title: 'Email', value: 'ta•••@example.com', chevron: false),
                AppListRow(icon: Icons.phone, title: 'Phone number', value: '\u200E+20•••••••78', chevron: false),
                AppListRow(icon: Icons.phone_android, title: 'Phone number', value: '\u200E+20 100 123 4567', chevron: false),
                AppListRow(icon: Icons.person_outline, title: 'Display name', value: 'tarek.abdelrahman.mohamed@example.com', chevron: false),
              ]),
              const SizedBox(height: 16),
              AppSection(title: 'Preferences', children: [
                AppListRow(icon: Icons.palette_outlined, title: 'Appearance', value: 'Light', onTap: () {}),
                AppListRow(icon: Icons.language, title: 'Language settings', value: 'English', onTap: () {}),
                AppListRow(icon: Icons.language, title: 'Language settings', value: 'Español (Latinoamérica)', onTap: () {}),
                AppListRow(icon: Icons.notifications_none, title: 'Notification settings', onTap: () {}),
              ]),
            ]),
          ),
        ),
        look: look,
        waitForBlink: false,
      );
    }
  });
}
