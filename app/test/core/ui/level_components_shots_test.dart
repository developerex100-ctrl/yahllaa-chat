import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'identity_roles.dart';

/// Not a regression test: a SCREENSHOT TOOL for the tier-page kit pieces (hero, entry tiles, setting rows, next-level card, store bar, item tile, recipient sheet,
/// scrolling onMedia tabs) in the light and dark look, English and Arabic, on a dark tier panel (centre, settings, store) and on the normal page (bag, gift),
/// plus the old store card next to AppItemTile. Does nothing unless LEVEL_SHOTS_DIR is set.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

const _tier = AppLevelColors(color: Color(0xFFE3B341), light: Color(0xFFF1E4C3));
const _silver = AppLevelColors(color: Color(0xFFD4B24C), light: Color(0xFFEDE3CB));

class _T {
  const _T(this.ar);
  final bool ar;
  String call(String en, String arabic) => ar ? arabic : en;
}

Widget _badge(Color c) => Container(
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c, c.withValues(alpha: 0.35)])),
      alignment: Alignment.center,
      child: Text('V1', style: TextStyle(color: AppRole.fixedDarkText, fontWeight: FontWeight.w900, fontSize: 28)),
    );

Widget _panel(Widget child) => Container(
      decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.45), radius: 1.1, colors: [AppRole.fixedDarkSurface, AppRole.fixedDarkBg])),
      child: child,
    );

Widget _tierTile(BuildContext context, _T t, {bool selected = false, String? badge, double? progress}) => AppItemTile(
      image: _badge(const Color(0xFF3E7C95)),
      title: 'VIP 1',
      subtitle: t('3 days left - 5 days', 'باقي 3 أيام - 5 أيام'),
      selected: selected,
      mark: badge,
      preview: const Icon(Icons.visibility_outlined, size: 20),
      onPreview: () {},
      onTap: () {},
      loadingProgress: progress,
    );

Widget _original(BuildContext context, _T t) => Container(
      margin: context.paddingAll(5),
      decoration: BoxDecoration(borderRadius: 15.radius, color: ColorManager.surfaceCardColor),
      child: Column(children: [
        Align(alignment: AlignmentDirectional.topEnd, child: IconButton(onPressed: () {}, icon: const Icon(Icons.visibility_outlined, size: 20))),
        SizedBox(width: 100.w, height: 110.h, child: _badge(const Color(0xFF3E7C95))),
        Padding(padding: context.paddingSymmetric(horizontal: 6), child: Text('VIP 1', maxLines: 1, textAlign: TextAlign.center, style: context.bodyMedium.size(14).w600.colorExt(ColorManager.textPrimary))),
        Flexible(child: Padding(padding: context.paddingAll(3), child: Text(t('3 days left - 5 days', 'باقي 3 أيام - 5 أيام'), maxLines: 2, textAlign: TextAlign.center, style: context.bodyMedium.size(10).w600.colorExt(ColorManager.secondaryText)))),
        20.wBox,
      ]),
    );

Widget _center(BuildContext context, _T t) => _panel(
      Column(children: [
        SizedBox(height: 36.h),
        Text(t('VIP Center', 'مركز VIP'), style: context.bodyLarge.size(20).w700.colorExt(AppRole.fixedDarkText)),
        SizedBox(height: AppSpace.sm.h),
        AppLevelHero(emblem: _badge(const Color(0xFF3E7C95)), title: 'VIP 1', caption: t('36 of 60 days left', 'باقي 36 يومًا من 60'), progress: 0.6, actionLabel: t('Renew', 'جدّد'), actionIcon: Icons.refresh_rounded, onAction: () {}, colors: _silver),
        SizedBox(height: AppSpace.lg.h),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.lg.w),
            child: ListView(padding: EdgeInsets.zero, children: [
              AppSettingRow(icon: Icons.workspace_premium_outlined, title: t('VIP Icon', 'أيقونة VIP'), subtitle: t('Shown next to your name', 'تظهر بجانب اسمك'), statusLabel: t('On', 'مفعّل'), colors: _silver),
              AppSettingRow(icon: Icons.text_fields_rounded, title: t('Colored Name', 'الاسم الملوّن'), subtitle: t('Your name in a special color', 'اسمك بلون مميز'), statusLabel: t('On', 'مفعّل'), colors: _silver),
              SizedBox(height: AppSpace.sm.h),
              AppNextLevelCard(
                emblem: _badge(const Color(0xFFB5532F)),
                caption: t('Next level', 'المستوى التالي'),
                title: 'VIP 2',
                tag: t('In the store', 'في المتجر'),
                unlocks: const [Icons.visibility_off_outlined, Icons.person_off_outlined],
                unlocksLead: t('Unlocks 2 privileges:', 'يفتح امتيازين:'),
                unlocksItems: t('Hide Read, Hide Profile Visits', 'إخفاء القراءة، إخفاء الزيارات'),
                colors: _tier,
              ),
            ]),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.lg.w, AppSpace.sm.h, AppSpace.lg.w, AppSpace.lg.h),
          child: Row(children: [
            Expanded(child: AppEntryTile(icon: Icons.settings_outlined, title: t('VIP Settings', 'إعدادات VIP'), subtitle: t('Set your privileges', 'اضبط امتيازاتك'), onTap: () {}, style: AppEntryStyle.framed, colors: _silver)),
            SizedBox(width: AppSpace.sm.w),
            Expanded(child: AppEntryTile(icon: Icons.shopping_bag_outlined, title: t('VIP Bag', 'حقيبة VIP'), subtitle: t('5 items', '5 عناصر'), onTap: () {}, count: 2)),
            SizedBox(width: AppSpace.sm.w),
            Expanded(child: AppEntryTile(icon: Icons.storefront_outlined, title: t('VIP Store', 'متجر VIP'), subtitle: t('Buy or renew', 'اشتر أو جدّد'), onTap: () {}, style: AppEntryStyle.filled)),
          ]),
        ),
      ]),
    );

Widget _settings(BuildContext context, _T t) => _panel(
      Column(children: [
        SizedBox(height: 36.h),
        Text(t('VIP Settings', 'إعدادات VIP'), style: context.bodyLarge.size(20).w700.colorExt(AppRole.fixedDarkText)),
        AppLevelHero(emblem: _badge(const Color(0xFF3E7C95)), title: 'VIP 1', caption: t('5 of 12 privileges in your level', '5 من 12 امتيازًا في مستواك'), colors: _silver),
        SizedBox(height: AppSpace.lg.h),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.lg.w),
            child: ListView(padding: EdgeInsets.zero, children: [
              AppSettingRow(icon: Icons.chat_bubble_outline, title: t('Chat Bubble', 'فقاعة الدردشة'), subtitle: t('The look of your message bubble', 'شكل فقاعة رسائلك'), value: true, onChanged: (_) {}, colors: _silver),
              AppSettingRow(icon: Icons.public_off_outlined, title: t('Hide Country', 'إخفاء الدولة'), subtitle: t('Hides your country from others', 'تخفي دولتك عن الآخرين'), value: false, onChanged: (_) {}, colors: _silver),
              AppSettingRow(icon: Icons.visibility_off_outlined, title: t('Hide Read', 'إخفاء القراءة'), subtitle: t('They will not see you read their message', 'لا يعرفون أنك قرأت رسالتهم'), value: false, onChanged: (_) {}, lockedLabel: t('Available in VIP 2', 'متاح في VIP 2')),
              AppSettingRow(icon: Icons.directions_car_outlined, title: t('Vehicle', 'المركبة'), subtitle: t('A vehicle you arrive with', 'مركبة تدخل بها الغرف'), value: false, onChanged: (_) {}, lockedLabel: t('Available in VIP 3', 'متاح في VIP 3')),
            ]),
          ),
        ),
      ]),
    );

Widget _store(BuildContext context, _T t, {required bool nofunds}) => _panel(
      Column(children: [
        SizedBox(height: 36.h),
        Stack(children: [
          Center(child: Padding(padding: EdgeInsets.only(top: 4.h), child: Text(t('VIP Store', 'متجر VIP'), style: context.bodyLarge.size(20).w700.colorExt(AppRole.fixedDarkText)))),
        ]),
        SizedBox(height: AppSpace.sm.h),
        SizedBox(
          height: 52.h,
          child: DefaultTabController(length: 8, initialIndex: 1, child: AppTabBar(kind: AppTabKind.onMedia, isScrollable: true, labels: [for (var i = 1; i <= 8; i++) 'VIP $i'])),
        ),
        AppLevelHero(emblem: _badge(const Color(0xFFB5532F)), title: 'VIP 2', pill: t('30 days', '30 يومًا'), caption: t('Includes 7 of 12 privileges', 'يتضمن 7 من 12 امتيازًا'), colors: _tier),
        const Spacer(),
        AppStoreBottomBar(
          price: '2,500,000',
          unit: t('coins', 'عملة'),
          currencyIcon: Icon(Icons.monetization_on, color: _tier.color, size: 26),
          note: t('for 30 days', 'لمدة 30 يومًا'),
          shortfall: nofunds ? t('You need 1,300,000 more coins', 'ينقصك 1,300,000 عملة') : null,
          actionLabel: nofunds ? t('Recharge', 'اشحن رصيدك') : t('Buy', 'اشترِ'),
          action: nofunds ? AppStoreAction.outlined : AppStoreAction.primary,
          onAction: () {},
          colors: _tier,
        ),
        SizedBox(height: AppSpace.xl.h),
      ]),
    );

Widget _bag(BuildContext context, _T t) => ColoredBox(
      color: ColorManager.scaffoldBg,
      child: Column(children: [
        SizedBox(height: 40.h),
        Text(t('VIP Bag', 'حقيبة VIP'), style: context.bodyLarge.size(20).w700.colorExt(AppRole.textPrimary)),
        SizedBox(height: AppSpace.md.h),
        Row(children: [
          Expanded(child: SizedBox(height: 230.h, child: _tierTile(context, t, selected: false, badge: t('In use', 'قيد الاستخدام')))),
          Expanded(child: SizedBox(height: 230.h, child: _tierTile(context, t, selected: true))),
        ]),
        Row(children: [
          Expanded(child: SizedBox(height: 230.h, child: _tierTile(context, t, progress: 0.4))),
          Expanded(child: SizedBox(height: 230.h, child: _tierTile(context, t))),
        ]),
        SizedBox(height: AppSpace.md.h),
        Text(t('before (left) / AppItemTile (right)', 'قبل (يسار) / AppItemTile (يمين)'), style: context.bodySmall.size(11).colorExt(AppRole.textSecondary)),
        Row(children: [
          Expanded(child: SizedBox(height: 230.h, child: Builder(builder: (c) => _original(c, t)))),
          Expanded(child: SizedBox(height: 230.h, child: _tierTile(context, t))),
        ]),
      ]),
    );

Widget _gift(BuildContext context, _T t, AppRecipientLookup l) => ColoredBox(
      color: AppRole.shadow(0.45),
      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Container(
          decoration: BoxDecoration(color: AppRole.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet.r))),
          child: AppRecipientSheet(
            thumb: _badge(const Color(0xFF3E7C95)),
            title: 'VIP 1',
            chip: t('7 days', '7 أيام'),
            primaryLabel: t('Use now', 'استخدم الآن'),
            primaryHint: t('Its 7 days start now', 'تبدأ مدة 7 أيام من الآن'),
            dividerLabel: t('or send it as a gift', 'أو ابعته هدية'),
            fieldLabel: t("Recipient's ID", 'آيدي المستلم'),
            controller: TextEditingController(text: l == AppRecipientLookup.notFound ? '99999999' : '482910'),
            lookup: l,
            recipientName: t('Sara Mahmoud', 'سارة محمود'),
            recipientId: Text('ID 482910', style: TextStyle(fontSize: 12, color: AppRole.textSecondary)),
            notFoundText: t('No user has this ID. Check the number and try again.', 'لا يوجد مستخدم بهذا الآيدي. تأكد من الرقم وحاول مرة أخرى.'),
            sendLabel: t('Send gift', 'ابعت هدية'),
            onSend: () {},
            onPrimary: () {},
          ),
        ),
      ]),
    );

void main() {
  final out = Platform.environment['LEVEL_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  final identity = loadIdentities().entries.firstWhere((e) => e.key == 'default');
  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final ar in [false, true]) {
      testWidgets('shot: ${look.name} ${ar ? 'ar' : 'en'}', (tester) async {
        if (!enabled) return;
        addTearDown(() => AppThemeMode.setForTest(null));
        PanelColors.install({'light': identity.value['light'], 'dark': identity.value['dark']});
        AppThemeMode.setForTest(look);
        tester.view.physicalSize = const Size(375, 812) * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final t = _T(ar);
        final key = GlobalKey();
        final shots = <String, Widget Function(BuildContext)>{
          'center': (c) => _center(c, t),
          'settings': (c) => _settings(c, t),
          'store_buy': (c) => _store(c, t, nofunds: false),
          'store_nofunds': (c) => _store(c, t, nofunds: true),
          'bag': (c) => _bag(c, t),
          'gift_found': (c) => _gift(c, t, AppRecipientLookup.found),
          'gift_missing': (c) => _gift(c, t, AppRecipientLookup.notFound),
        };
        for (final s in shots.entries) {
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: LightTheme.theme,
                builder: (c, w) => Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr, child: w!),
                home: Scaffold(body: Builder(builder: s.value)),
              ),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 2);
            final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
            File('$out/level_${look.name}_${ar ? 'ar' : 'en'}_${s.key}.png').writeAsBytesSync(bytes.buffer.asUint8List());
          });
        }
      });
    }
  }
}
