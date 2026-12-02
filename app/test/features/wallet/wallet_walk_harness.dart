// What the walk tests of the wallet screens share: the wallet alone (no gateways, agencies or other tabs), the real data source / use cases /
// blocs over a Dio whose adapter answers with the SHAPE the server sends (Modules/Wallet/Http/Resources, Modules/Mall MyStoreResource), and a
// router that records the requests and the route names a button pushes. The signed-in user is the owner's kind: gender 0, no profile row.
//
// The screens are drawn on the phone the app is drawn on: the design size and the text scaling of `app.dart` (400x900) on a 400x900 frame at a
// 2.75 pixel ratio, in the app's own theme (`AppLook`), with the fonts a phone has (the app's font, the icon font), so what a shot shows is
// what the owner sees: [walkPhone], [walkRatio], [loadWalkFonts], [withPhoneShadows].

import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:easy_localization/easy_localization.dart' show EasyLocalization, AssetLoader;
import 'package:easy_localization/src/localization.dart' show Localization;
import 'package:easy_localization/src/translations.dart' show Translations;
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:general/src/core/base/nav_tab.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart' show AppLook, AppThemeMode, ThemeChoice, ConstantsManager, DioFactory, EndPoints, MyDataModel, PanelColors;
import 'package:general/src/features/wallet/spend/spend_guard.dart';
import 'package:general/src/features/wallet/wallet_module.dart';
import 'package:general/src/features/wallet/web_recharge_result.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

/// One request the screens made: the method, the path with its query, and the body (a Map, a FormData or null).
class Sent {
  Sent(this.method, this.uri, this.body);
  final String method;
  final Uri uri;
  final Object? body;
  /// The path as the server routes it (the app's base address carries the `/api` prefix).
  String get path => uri.path.startsWith('/api/') ? uri.path.substring(4) : uri.path;
  @override
  String toString() => '$method $path${uri.hasQuery ? '?${uri.query}' : ''}';
}

final List<Sent> sent = [];

/// What the fake server answers for a path; a test sets these before it pumps.
final Map<String, Object?> answers = {};

/// The envelope every answer has: `Common::apiResponse`.
String envelope(Object? data, {String message = ''}) => jsonEncode({'success': true, 'message': message, 'data': data, 'paginates': null});

/// The answer of a list the server pages (`ApiResponseService::paginationData`: the page and the last page sit under `meta`).
String pagedEnvelope(List<Object?> rows, {int page = 1, int last = 1}) => jsonEncode({
      'success': true,
      'message': '',
      'data': rows,
      'paginates': {
        'meta': {'current_page': page, 'last_page': last, 'per_page': 15, 'total': rows.length},
        'links': {'first': null, 'last': null, 'prev': null, 'next': null},
      },
    });

class _Adapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    sent.add(Sent(options.method, options.uri, options.data));
    final path = options.uri.path.startsWith('/api/') ? options.uri.path.substring(4) : options.uri.path;
    final key = '${options.method} $path';
    final byQuery = '$key?${options.uri.query}';
    final body = answers[byQuery] ?? answers[key];
    final text = body is String ? body : envelope(body ?? <Object?>[]);
    // the server answers a refusal (Common::apiResponse with success false) with 422
    return ResponseBody.fromString(
      text,
      text.contains('"success":false') ? 422 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// The calls the data source makes, over the fake adapter.
class FakeFactory implements DioFactory {
  FakeFactory() : dio = Dio(BaseOptions(baseUrl: 'http://test.invalid'))..httpClientAdapter = _Adapter();
  final Dio dio;

  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParameters,
          Options? options,
          Map<String, dynamic>? headers,
          bool forceRefresh = false,
          Duration? cacheDuration,
          ProgressCallback? onSendProgress,
          CancelToken? cancelToken}) =>
      dio.get(path, queryParameters: queryParameters);

  @override
  Future<Response<dynamic>> post(String path,
          {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      dio.post(path, data: data, queryParameters: queryParameters);

  @override
  Future<Response<dynamic>> delete(String path,
          {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      dio.delete(path, data: data, queryParameters: queryParameters);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The Arabic words a test gives the screens (the wallet's own and the base's, as the server delivers them); null keeps every key as its
/// own text, which is right for English and for a walk that only looks at the layout.
Map<String, dynamic>? walkArabic;

/// The English words the server ships for keys whose text is not the key (the plural forms of the coin unit); null keeps every key as its own text.
Map<String, dynamic>? walkEnglish;

/// The language machinery the real app's root provides (the screens read `context.locale`), with no texts of its own: what `.tr()` answers
/// is put in by [pumpWalk] (a key shows as itself in English, and as [walkArabic] says in Arabic).
class _NoTexts extends AssetLoader {
  const _NoTexts();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => <String, dynamic>{};
}

/// The route names a button pushed that nobody serves (the feature's own routes are served by [WalletModule]).
final List<String> pushed = [];

/// The app's own navigator key (`app.dart` gives it to its MaterialApp): the dialog of a payment's result is opened on `SafeNavigator`,
/// which reads it.
final GlobalKey<NavigatorState> walkNav = navKey;
final GlobalKey shotKey = GlobalKey();

/// What is on screen now, as the phone draws it (one pixel per physical pixel of the frame).
Future<ui.Image> capture(WidgetTester tester) async {
  final image = await tester.runAsync(() {
    final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    return boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
  });
  return image!;
}

/// Writes [image] as <dir>/<name>.png.
Future<void> writePng(WidgetTester tester, ui.Image image, String dir, String name) async {
  await tester.runAsync(() async {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// With WALK_SHOTS=<dir> set, writes what is on screen as <dir>/<name>.png so a person can look at the layout (the tests do not need it).
Future<void> shot(WidgetTester tester, String name) async {
  final dir = Platform.environment['WALK_SHOTS'];
  if (dir == null || dir.isEmpty) return;
  await writePng(tester, await capture(tester), dir, name);
}

/// The test engine paints a shadow as a hard black outline unless this is off; a phone paints it soft. The framework checks the flag after
/// every test, so whoever turns it off (a shot) turns it back on before the test ends.
Future<void> withPhoneShadows(Future<void> Function() body) async {
  debugDisableShadows = false;
  try {
    await body();
  } finally {
    debugDisableShadows = true;
  }
}

void walkSetUp() {
  // the image cache of the pictures opens a Hive box
  Hive.init(Directory.systemTemp.createTempSync('wallet_walk_hive').path);
  sent.clear();
  answers.clear();
  pushed.clear();
  navTabs.clear();
  userProfileSections.clear();
  MyDataModel.fromJson({
    'id': 3,
    'name': 'Sara',
    'uid': '1234567',
    'bio': '',
    'profile': {'joined_at': '2026-01-02'},
  });
  GetIt.instance.registerSingleton<DioFactory>(FakeFactory());
  WalletModule().registerDependencies(GetIt.instance);
}

Future<void> walkTearDown() async {
  Places.clear();
  navTabs.clear();
  userProfileSections.clear();
  AppThemeMode.setForTest(null);
  await GetIt.instance.reset();
}

/// The three identities the panel's six colours make (the defaults, a red, a cream yellow), each `{light: {roles}, dark: {roles}}` as the
/// server's `PanelPalette` computes them (`identities/<name>.json`): a screen is judged in each of them, because a role is only the right
/// one if it is right in all.
const List<String> walletIdentities = ['default', 'red', 'yellow_cream'];

/// Puts identity [name] in force. The test config re-installs the bundled colours before every test, so this goes inside the test.
void installIdentity(String name, {String dir = 'test/features/wallet/identities'}) {
  final roles = jsonDecode(File('$dir/$name.json').readAsStringSync()) as Map<String, dynamic>;
  PanelColors.install({'version': name, 'light': roles['light'], 'dark': roles['dark']});
}

/// The phone of the shots and the walks: what `app.dart` calls the design size, on a frame of that size.
const Size walkPhone = Size(400, 900);

/// Physical pixels per logical pixel of the phone the owner holds (the pictures are one pixel per physical pixel).
const double walkRatio = 2.75;

/// Draws [page] the way `app.dart` draws a screen: its design size and text scaling, the app's theme for the look in force, left to right or
/// (with [rtl], and the Arabic of [walkArabic]) right to left. [ratio] is the pixel ratio of the frame: a test that reads colours from the
/// pixels needs no more than 1, a shot for a person [walkRatio].
Future<void> pumpWalk(
  WidgetTester tester,
  Widget page, {
  bool dark = false,
  bool rtl = false,
  double textScale = 1,
  double ratio = walkRatio,
}) async {
  AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
  ConstantsManager.colorsNotifier.value++;
  tester.view.physicalSize = walkPhone * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  final module = WalletModule();
  SharedPreferences.setMockInitialValues({});
  await tester.runAsync(EasyLocalization.ensureInitialized);
  // what `.tr()` answers: the words the app's root would have loaded for the language (the root's delegate loads them; this app has none)
  Localization.load(Locale(rtl ? 'ar' : 'en'), translations: Translations((rtl ? walkArabic : walkEnglish) ?? <String, dynamic>{}), ignorePluralRules: false);
  await tester.pumpWidget(EasyLocalization(
    supportedLocales: const [Locale('en'), Locale('ar')],
    path: 'none',
    fallbackLocale: const Locale('en'),
    startLocale: Locale(rtl ? 'ar' : 'en'),
    ignorePluralRules: false,
    assetLoader: const _NoTexts(),
    child: ScreenUtilInit(
    designSize: walkPhone,
    minTextAdapt: true,
    splitScreenMode: true,
    useInheritedMediaQuery: true,
    enableScaleText: () => true,
    builder: (_, __) => AppLook(
      builder: (context, look) => MaterialApp(
        theme: look.theme,
        darkTheme: look.theme,
        themeMode: look.themeMode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(key: shotKey, child: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!)),
        ),
        navigatorKey: walkNav,
        onGenerateRoute: (s) {
          if (s.name == '/') return MaterialPageRoute<void>(settings: s, builder: (_) => page);
          final own = module.generateRoute(s);
          if (own != null) return own;
          pushed.add(s.name ?? '?');
          return MaterialPageRoute<void>(settings: s, builder: (_) => const Scaffold(body: Text('stub')));
        },
      ),
    ),
  )));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Lets the blocs and the fake server answer (their futures finish on microtasks, so pumping is enough).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The web page a payment ends on tells the wallet how it went (`WebViewBridge.pageResult`). Over the page that is up, a web view opens and the
/// wallet is handed what that page says the way the bridge hands it: [result] is the page's `<pre>` JSON; [form] makes it the address of an
/// order form instead of a payment's. The wallet closes the web page and opens its dialog over the page beneath, which is left open.
Future<void> openRechargeResult(WidgetTester tester, Map<String, Object?> result, {bool form = false}) async {
  unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('the web view')))));
  await settle(tester);
  final html = jsonEncode('<html><body><pre>${jsonEncode(result)}</pre></body></html>');
  final handled = showWebRechargeResult(tester.element(find.text('the web view')), '${EndPoints.domainURL}${form ? '/forms/order' : '/pay/return'}', html);
  expect(handled, isTrue);
  // the page is read off the main isolate, which answers on real time, not the test clock
  for (var wait = 0; wait < 20 && find.byType(Dialog).evaluate().isEmpty; wait++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await settle(tester);
}

/// Opens the spend dialog on the page that is up, the way a purchase or a gift sheet does: through [SpendGuard] (so the dialog is the one
/// `AppDialog.open` shows, over its curtain), with the caller's [title], [item] and [price], and the server answering [balance] for the user.
/// [shortfall] is the gift sheet's "this does not cover it" view, which has no title of
/// its own to send. The dialog is left open, as a person would see it.
Future<void> openSpendDialog(
  WidgetTester tester, {
  String title = 'Send gift',
  String item = 'Rose',
  int price = 250,
  int balance = 1500,
  bool shortfall = false,
}) async {
  final page = tester.element(find.byType(Scaffold).first);
  final quoteLoader = SpendGuard.quoteLoader;
  SpendGuard.quoteLoader = ({String? priceConfigKey}) async => SpendQuote(balance: balance);
  addTearDown(() => SpendGuard.quoteLoader = quoteLoader);
  if (shortfall) {
    unawaited(SpendGuard.showShortfall(page, price: price, balance: balance));
  } else {
    unawaited(SpendGuard.confirm(page, title: title, price: price, itemName: item));
  }
  await settle(tester);
}

/// The SDK's icon font (the arrows, the ticks), which a widget test does not load by itself: without it every icon is an empty square.
File? _iconFontFile() {
  const rel = 'material_fonts/materialicons-regular.otf';
  final roots = <String>[];
  for (var dir = File(Platform.resolvedExecutable).parent; dir.path != dir.parent.path; dir = dir.parent) {
    roots.add('${dir.path}/artifacts');
    roots.add('${dir.path}/cache/artifacts');
    roots.add(dir.path);
  }
  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk != null && sdk.isNotEmpty) roots.add('$sdk/bin/cache/artifacts');
  for (final root in roots) {
    final file = File('$root/$rel');
    if (file.existsSync()) return file;
  }
  return null;
}

/// Loads the icon font; false when the SDK it lives in cannot be found (a shot must then say so, not draw squares).
Future<bool> loadIconFont() async {
  final file = _iconFontFile();
  if (file == null) return false;
  final loader = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
  await loader.load();
  return true;
}

/// A face with Arabic letters, registered as the `sans-serif` the app's texts fall back to (`TextWidget`): a phone has one, a widget test has
/// none, and Arabic would be empty boxes. Windows' Arial, whose Arabic is a plain Naskh like a phone's; false when it is not there.
Future<bool> loadArabicFace() async {
  final file = File('${Platform.environment['SystemRoot'] ?? 'C:/Windows'}/Fonts/arial.ttf');
  if (!file.existsSync()) return false;
  final loader = FontLoader('sans-serif')..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
  await loader.load();
  return true;
}

/// The app's own font (assets/fonts/app) in place of the test font, whose letters are all a full em wide: with it a text takes the
/// space it takes on a phone, so an overflow found here is an overflow there. And the icon font, so an arrow is an arrow, and a face for
/// the Arabic letters. Says whether the last two were found (a walk does not need them; a shot does).
Future<({bool icons, bool arabic})> loadWalkFonts() async {
  final loader = FontLoader('AppFont');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('assets/fonts/app/NotoSans-$f.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
  final icons = await loadIconFont();
  final arabic = await loadArabicFace();
  await initializeDateFormatting('en');
  await initializeDateFormatting('ar');
  return (icons: icons, arabic: arabic);
}
