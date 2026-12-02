import 'dart:async';
// What the walk tests of the moments screens share: a moments-only install (no gifts, levels, vip, social places), the real
// data source / use cases / blocs over a Dio whose adapter answers with the SHAPE the server sends (taken from
// Modules/Moment/Transformers: MomentResource, UserResource, MomentCommmintResource, MomentlikesResource), and a router that
// records the requests and the route names a button pushes. The signed-in user is the owner's kind: gender 0, no profile row.

import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:easy_localization/easy_localization.dart' show EasyLocalization, AssetLoader;
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:general/src/core/base/nav_tab.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show AppLook, AppThemeMode, ThemeChoice, ConstantsManager, DioFactory, MyDataModel;
import 'package:general/src/features/moment/moment_module.dart';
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

/// Requests (`METHOD /path`) the fake server never answers: a screen shows what it draws while it waits.
final Set<String> hold = {};

/// The server's user resource for a person with no profile row and no level, vip, frame or gift features.
Map<String, Object?> serverUser({int id = 9, String name = 'Omar', String uid = '7654321'}) => {
      'id': id,
      'uid': uid,
      'name': name,
      'image': '',
      'receiver_level': 0,
      'sender_level': 0,
      'receiver_img': '',
      'sender_img': null,
      'vip': null,
      'new_vip': {'vip_img': '', 'colored_name': ''},
      'has_color_name': false,
      'color_name': '',
      'frame_id': '0',
      'frame': '',
      'senderLevel': 0,
      'reciverLevel': 0,
      'now_room': {'is_in_room': false, 'uid': 0, 'is_mine': false, 'password_status': false},
      'type_user': 0,
      'age': 0,
      'gender': 1,
      'is_follow': false,
      'is_friend': false,
      'user_types': null,
      'deleted_at': null,
    };

/// The server's moment resource.
Map<String, Object?> serverMoment({int id = 5, int userId = 9, String text = 'Hello there', int comments = 2, int likes = 3, bool liked = false, List<String> images = const [], int views = 2400, bool followsAuthor = false, String? firstComment, String firstCommentBy = 'Mona Hassan'}) => {
      'id': id,
      'user_id': userId,
      'description': text,
      'comment_num': comments,
      'like_num': likes,
      'gifts_count': 0,
      'created_at': '2026-10-30T10:00:00.000000Z',
      'updated_at': '2026-10-30T10:00:00.000000Z',
      'img': '',
      'is_like': liked,
      'liked_by_me': liked,
      'views_count': views,
      'is_following_author': followsAuthor,
      'first_comment': firstComment == null ? null : {'user_name': firstCommentBy, 'text': firstComment},
      'width': images.isEmpty ? null : 800,
      'height': images.isEmpty ? null : 600,
      'images': [for (final i in images) {'id': 1, 'moment_id': id, 'image': i, 'created_at': null, 'updated_at': null}],
      'user': serverUser(id: userId),
    };

/// The answer of `GET moments/feed`: the moments and where the next page starts.
String feedAnswer(List<Object?> moments, {String? next, bool more = false}) =>
    jsonEncode({'success': true, 'message': '', 'data': moments, 'paginates': {'next_cursor': next, 'has_more': more}});

/// The answer of `GET moments/search`: the moments and how many match in all.
String searchAnswer(List<Object?> moments, {int? total}) => jsonEncode({
      'success': true,
      'message': '',
      'data': moments,
      'paginates': {
        'meta': {'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': total ?? moments.length},
        'links': {}
      }
    });

/// The envelope every answer has: `Common::apiResponse`.
String envelope(Object? data, {String message = ''}) => jsonEncode({'success': true, 'message': message, 'data': data, 'paginates': null});

class _Adapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    sent.add(Sent(options.method, options.uri, options.data));
    final path = options.uri.path.startsWith('/api/') ? options.uri.path.substring(4) : options.uri.path;
    final key = '${options.method} $path';
    final byQuery = '$key?${options.uri.query}';
    if (hold.contains(key)) await Completer<void>().future;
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

/// The three calls the moments data source makes, over the fake adapter.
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

/// The language machinery the real app's root provides (the screens read `context.locale`), with no texts: a key shows as itself.
class _NoTexts extends AssetLoader {
  const _NoTexts([this.arabic = const <String, dynamic>{}]);
  final Map<String, dynamic> arabic;
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => locale.languageCode == 'ar' ? arabic : <String, dynamic>{};
}

/// The route names a button pushed that nobody serves (the moments' own routes are served by [MomentModule]).
final List<String> pushed = [];
final GlobalKey<NavigatorState> walkNav = GlobalKey<NavigatorState>();
final GlobalKey shotKey = GlobalKey();

/// With MOMENT_SHOTS=<dir> set, writes what is on screen as <dir>/<name>.png so a person can look at the layout (the tests do not need it).
Future<void> shot(WidgetTester tester, String name) async {
  final dir = Platform.environment['MOMENT_SHOTS'];
  if (dir == null || dir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void walkSetUp() {
  // the image cache of the pictures opens a Hive box
  Hive.init(Directory.systemTemp.createTempSync('moment_walk_hive').path);
  sent.clear();
  answers.clear();
  hold.clear();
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
  MomentModule().registerDependencies(GetIt.instance);
}

Future<void> walkTearDown() async {
  Places.clear();
  navTabs.clear();
  userProfileSections.clear();
  AppThemeMode.setForTest(null);
  await GetIt.instance.reset();
}

Future<void> pumpWalk(
  WidgetTester tester,
  Widget page, {
  bool dark = false,
  bool rtl = false,
  double textScale = 1,
  Map<String, dynamic> arabic = const <String, dynamic>{},
}) async {
  AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
  ConstantsManager.colorsNotifier.value++;
  // the screenshots can be drawn at another phone width (MOMENT_SHOTS_WIDTH, e.g. 393); the tests keep 375
  final width = double.tryParse(Platform.environment['MOMENT_SHOTS_WIDTH'] ?? '') ?? 375;
  tester.view.physicalSize = Size(width * 3, 812 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final module = MomentModule();
  SharedPreferences.setMockInitialValues({});
  await tester.runAsync(EasyLocalization.ensureInitialized);
  await tester.pumpWidget(EasyLocalization(
    supportedLocales: const [Locale('en'), Locale('ar')],
    path: 'none',
    fallbackLocale: const Locale('en'),
    startLocale: Locale(rtl ? 'ar' : 'en'),
    assetLoader: _NoTexts(arabic),
    child: ScreenUtilInit(
    designSize: const Size(375, 812),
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

/// The app's own font (assets/fonts/app) in place of the test font, whose letters are all a full em wide: with it a text takes the
/// room it takes on a phone, so an overflow found here is an overflow there.
Future<void> loadWalkFonts() async {
  final loader = FontLoader('AppFont');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('assets/fonts/app/NotoSans-$f.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
  await initializeDateFormatting('en');
  await initializeDateFormatting('ar');
}
