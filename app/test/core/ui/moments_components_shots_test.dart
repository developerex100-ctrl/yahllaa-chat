import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

/// Not a regression test: a SCREENSHOT TOOL for the moments kit pieces (search field, composer prompt, status strip, trend strip, feed post
/// card, heart burst, skeleton shapes, empty and no-result panels) put together like the approved design (360 x 780 at 3x), in the light and
/// dark look, English and Arabic. Does nothing unless MOMENTS_SHOTS_DIR is set; writes moments_<look>_<en|ar>_<screen>.png.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

const _names = {
  'en': ['Ahmed Samir', 'Noura Hoda', 'Karim Adel', 'Mona Hassan', 'Yasser Fouad', 'Hala Saeed'],
  'ar': ['أحمد سمير', 'نور الهدى', 'كريم عادل', 'منى حسن', 'ياسر فؤاد', 'هالة سعيد'],
};
const _colors = [Color(0xFF2F6FED), Color(0xFFC2410C), Color(0xFF7C3AED), Color(0xFF0F766E), Color(0xFFBE185D), Color(0xFF4D7C0F)];

Widget _pic(List<Color> c) => DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c)),
      child: const SizedBox.expand(),
    );

final _sunset = _pic(const [Color(0xFFFFB074), Color(0xFFD9867A), Color(0xFF3A2561), Color(0xFF1C1538)]);
final _sky = _pic(const [Color(0xFF7CC8E6), Color(0xFFB9F1F2), Color(0xFF8FD0EA)]);
final _trendPics = [
  _pic(const [Color(0xFF3B3FA8), Color(0xFFB9C6F5)]),
  _pic(const [Color(0xFF7CC8E6), Color(0xFF1F7A82)]),
  _pic(const [Color(0xFFF6D77B), Color(0xFFB0453B)]),
  _pic(const [Color(0xFFF7A072), Color(0xFF3A2561)]),
];

Widget _avatar(int i, String name, double size) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _colors[i % 6]),
      child: Text(name.characters.first, style: TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w700, fontSize: size * 0.42)),
    );

class _S {
  const _S(this.ar);
  final bool ar;
  String call(String en, String arabic) => ar ? arabic : en;
  List<String> get n => _names[ar ? 'ar' : 'en']!;
}

Widget _search(BuildContext c, _S t, {String? text, bool results = false}) => Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.md.w, vertical: AppSpace.sm.h),
      child: Row(children: [
        if (results) ...[
          SizedBox(width: 36.w, child: AppSvgIcon(AppSvg.back, color: AppRole.textPrimary)),
          ],
        Expanded(child: AppSearchField(controller: TextEditingController(text: text), hint: t('Search moments', 'ابحث في اللحظات'), autofocus: results, onClose: results ? () {} : null)),
      ]),
    );

Widget _composer(_S t) => Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.md.w, vertical: AppSpace.xs.h),
      child: AppComposerPrompt(avatar: _avatar(0, t.n[0], 40), hint: t('What is on your mind?', 'بتفكر في إيه؟'), onTap: () {}),
    );

Widget _status(_S t) => AppStatusStrip(items: [
      AppStatusItem(avatar: _avatar(0, t.n[0], AppStatusCard.avatarSize), name: t('My status', 'حالتي'), canAdd: true),
      for (int i = 1; i < 6; i++) AppStatusItem(cover: i < 5 ? _trendPics[i % 4] : null, avatar: _avatar(i, t.n[i], AppStatusCard.avatarSize), name: t.n[i].split(' ').first, state: i < 4 ? AppRingState.unseen : AppRingState.seen),
    ]);

Widget _trend(_S t) => Padding(
      padding: EdgeInsets.only(top: AppSpace.sm.h),
      child: AppHorizontalStrip(
        title: t('Trending', 'الترند'),
        subtitle: t('last 48 hours', 'آخر 48 ساعة'),
        leading: AppSvgIcon(AppSvg.flame, size: 22, color: AppRole.accent),
        height: 150,
        itemCount: 4,
        itemBuilder: (_, i) => AppTrendCard(image: _trendPics[i], label: const ['1.2K', '980', '640', '512'][i]),
      ),
    );

Widget _post(_S t, {int who = 0, Widget? media, double ratio = 1, bool follow = false, bool liked = false, String? query}) {
  final bodies = t.ar
      ? ['صباح الخير يا جماعة، النهارده الجو جميل جدًا والغروب كان خيال.', 'من أجمل الأماكن اللي زرتها السنة دي، أنصحكم تروحوها.']
      : ['Good morning everyone, the weather is lovely today and the sunset was unreal.', 'One of the best places I visited this year, highly recommend it.'];
  final comments = who == 0 ? '14' : '6';
  return Padding(
    padding: EdgeInsets.fromLTRB(AppSpace.md.w, AppSpace.sm.h, AppSpace.md.w, 0),
    child: AppFeedPostCard(
      publisherName: t.n[who],
      publisherAvatar: _avatar(who, t.n[who], 40),
      time: who == 0 ? t('5 min ago', 'من 5 دقايق') : t('2 hours ago', 'من ساعتين'),
      headerAction: follow ? AppPillAction(label: t('Follow', 'متابعة'), onTap: () {}) : null,
      trailing: SizedBox(width: 36, child: AppSvgIcon(AppSvg.more, color: AppRole.textSecondary)),
      body: bodies[who == 0 ? 0 : 1],
      highlight: query,
      media: media ?? (who == 0 ? _sunset : _sky),
      mediaAspectRatio: ratio,
      liked: liked,
      likeLabel: who == 0 ? '129' : '48',
      commentLabel: comments,
      onLike: () {},
      onComment: () {},
      onShare: () {},
      viewsLabel: who == 0 ? '2.4K' : '860',
      firstCommentName: t.n[3],
      firstCommentText: t('Good morning, beautiful shot, keep it up', 'صباح النور، تصوير رائع ربنا يديك الصحة'),
      allCommentsLabel: t('View all comments ($comments)', 'عرض كل التعليقات ($comments)'),
    ),
  );
}

Widget _screen(BuildContext c, String name, _S t, GlobalKey<AppHeartBurstState> burst) {
  final q = t('morning', 'صباح');
  switch (name) {
    case 'home':
      return ListView(padding: EdgeInsets.zero, children: [_search(c, t), _composer(t), _status(t), _trend(t), _post(t, liked: true), _post(t, who: 1, ratio: 16 / 9, follow: true)]);
    case 'nooptional':
      return ListView(padding: EdgeInsets.zero, children: [_search(c, t), _composer(t), _post(t, liked: true), _post(t, who: 1, ratio: 16 / 9, follow: true)]);
    case 'feed':
      return ListView(padding: EdgeInsets.zero, children: [
        _post(t, liked: true, media: AppHeartBurst(key: burst, child: _sunset)),
        _post(t, who: 1, ratio: 16 / 9, follow: true),
      ]);
    case 'loading':
      return ListView(padding: EdgeInsets.zero, children: [
        _search(c, t),
        _composer(t),
        AppSkeleton.statusStrip(),
        AppSkeleton.trendStrip(),
        Padding(padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0), child: AppSkeleton.post()),
      ]);
    case 'empty':
      return ListView(padding: EdgeInsets.zero, children: [
        _search(c, t),
        _composer(t),
        _status(t),
        SizedBox(
          height: 330.h,
          child: AppEmptyState(
            art: Image.file(File('test/core/ui/fixtures/moments_empty_state_art.png'), width: 112.w, height: 112.w),
            primaryAction: true,
            title: t('Follow people or post your first moment', 'تابع ناس أو انشر أول لحظة'),
            actionLabel: t('Post a moment', 'انشر لحظة'),
            onAction: () {},
          ),
        ),
      ]);
    case 'results':
      return ListView(padding: EdgeInsets.zero, children: [
        _search(c, t, text: q, results: true),
        Padding(padding: EdgeInsetsDirectional.fromSTEB(16.w, 4.h, 16.w, 0), child: Text(t('3 results for "$q"', '3 نتايج لـ «$q»'), style: AppText.preview(c))),
        _post(t, query: q),
        _post(t, who: 1, ratio: 16 / 9, follow: true, query: q),
      ]);
    default:
      return Column(children: [
        _search(c, t, text: t('xyzzy', 'كتاكيت'), results: true),
        SizedBox(height: 90.h),
        AppEmptyState(
          art: const AppQuietDisc(AppSvg.search),
          primaryAction: true,
          title: t('No results', 'مفيش نتايج'),
          message: t('No moments with "xyzzy". Try another word.', 'مفيش لحظات فيها «كتاكيت». جرّب كلمة تانية.'),
          actionLabel: t('Clear search', 'مسح البحث'),
          onAction: () {},
        ),
      ]);
  }
}

void main() {
  final out = Platform.environment['MOMENTS_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/segoeui.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/segoeui.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final ar in [false, true]) {
      testWidgets('shots: ${look.name} ${ar ? 'ar' : 'en'}', (tester) async {
        if (!enabled) return;
        addTearDown(() => AppThemeMode.setForTest(null));
        AppThemeMode.setForTest(look);
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final t = _S(ar);
        final key = GlobalKey();
        for (final s in ['home', 'feed', 'nooptional', 'loading', 'empty', 'results', 'nores']) {
          final burst = GlobalKey<AppHeartBurstState>();
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: LightTheme.theme,
                builder: (c, w) => Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr, child: w!),
                home: Scaffold(backgroundColor: ColorManager.scaffoldBg, body: SafeArea(child: Builder(builder: (c) => _screen(c, s, t, burst)))),
              ),
            ),
          ));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
          await tester.pump(const Duration(milliseconds: 300));
          if (s == 'feed') {
            burst.currentState!.play();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
          }
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 3);
            final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
            File('$out/moments_${look.name}_${ar ? 'ar' : 'en'}_$s.png').writeAsBytesSync(bytes.buffer.asUint8List());
          });
        }
      });
    }
  }
}
