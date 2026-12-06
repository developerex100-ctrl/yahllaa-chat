// The agency list a user with no agency opens from his profile (SearchForAgencyScreen, "Agency Center" on the classic look). Dina 11-18: with no agency
// on the server the page stayed empty under its title, no word and no way on. Now: an empty answer is a panel that says so in the server's words with
// the way to join one (the existing search by ID; Create Agency stays the page's own button), a failed or a stuck load is the error panel with a retry.
// The error pictures are a server that is down (503): the app's own words, not a message the fake server would write in one language.
// The agencies module runs as installed, over a fake server.
// Pictures in `goldens/` (360x780 at ratio 1): agency_list_<empty|error>_<light|dark>_<en|ar>.png. The Arabic is the server's own texts, read from the
// backend checkout named by I18N_SERVER_REPO (the Arabic pictures are skipped when it is unset). Make or renew them with:
// I18N_SERVER_REPO=<backend> flutter test test/features/agency/agency_list_empty_state_test.dart --update-goldens
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/agency_routes.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/agency_search.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/search_for_agency_screen.dart';

import '../../support/golden_fonts.dart';
import '../../support/translation_files.dart';
import '../../support/settle_cache_spaces.dart';

/// Hands every call to [_dio].
class _Factory implements DioFactory {
  _Factory(this._dio);
  final Dio _dio;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) => _dio.post(path, data: data, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server of `POST agencies/filter?keyword=&page=`: answers [status] with [agencies] (or the [pages] entry of the page asked), or holds every call
/// until [release], or fails as a phone with no connection ([offline]). [calls] keeps each call's keyword and page. [lastPage] is the server's page count.
/// A page named in [failPages] answers 500.
class _Server implements HttpClientAdapter {
  _Server({this.status = 200, this.agencies = const [], this.pages, this.hold = false, this.offline = false, this.lastPage, Set<String>? failPages})
      : failPages = failPages ?? {};

  final int status;
  final List<Map<String, dynamic>> agencies;
  final Map<String, List<Map<String, dynamic>>>? pages;
  final bool hold;
  final bool offline;
  final int? lastPage;
  final Set<String> failPages;
  final calls = <String>[];
  final _held = <Completer<ResponseBody>>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    final q = options.uri.queryParameters;
    calls.add('keyword=${q['keyword']} page=${q['page']}');
    if (offline) throw DioException.connectionError(requestOptions: options, reason: 'no network');
    if (hold) {
      final c = Completer<ResponseBody>();
      _held.add(c);
      return c.future;
    }
    return Future.value(
      ResponseBody.fromString(
        status == 200 && !failPages.contains(q['page'])
            ? jsonEncode({
              'message': '',
              'data': {'agencies': pages?[options.uri.queryParameters['page']] ?? agencies, 'agency_masters': <dynamic>[]},
              if (lastPage != null) 'paginates': {'meta': {'last_page': lastPage}},
            })
            : jsonEncode({'message': 'Server Error'}),
        failPages.contains(q['page']) ? 500 : status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
  }

  /// Ends the held calls (a test must not leave them open).
  void release() {
    for (final c in _held) {
      if (!c.isCompleted) c.complete(ResponseBody.fromString('{}', 500));
    }
  }

  @override
  void close({bool force = false}) {}
}

final String? _server = Platform.environment['I18N_SERVER_REPO'];

/// The longest the list may spin (the list is a POST: no retry, and the client waits 30 s per phase).
const _cap = Duration(seconds: 20);

void main() {
  late Directory tmp;
  late _Server server;

  setUpAll(() async {
    await loadGoldenFonts();
    tmp = Directory.systemTemp.createTempSync('agency_list_empty');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await settleCacheSpaces();
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // the OS cleans its temp folder
    }
  });

  Future<void> install(_Server s) async {
    server = s;
    await di.reset();
    di.registerSingleton<DioFactory>(_Factory(Dio()..httpClientAdapter = s));
    AgencyModule().registerDependencies(di);
  }

  setUp(() async {
    Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));
    await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'en');
  });

  tearDown(() async {
    server.release();
    AppThemeMode.setForTest(null);
  });

  /// [realSearch] opens the module's own search by ID (it empties the shared list bloc when it opens), every other route is a blank page.
  Future<void> pump(WidgetTester t, {List<String>? pushed, Size size = const Size(360, 780), bool rtl = false, GlobalKey? key, bool realSearch = false}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // runs before the reset (last added, first run): the page is gone while its bloc is still registered, even after a failure
    addTearDown(() => t.pumpWidget(const SizedBox()));
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: size,
          builder:
              (_, __) => AppLook(
                builder:
                    (_, look) => MaterialApp(
                      debugShowCheckedModeBanner: false,
                      theme: goldenTheme(look.theme),
                      darkTheme: goldenTheme(look.theme),
                      themeMode: look.themeMode,
                      builder:
                          (context, c) => Directionality(
                            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                            child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'AppFont', fontFamilyFallback: ['NotoSansArabic']), child: c!),
                          ),
                      onGenerateRoute: (s) {
                        pushed?.add(s.name ?? '');
                        if (realSearch && s.name == AgencyRoutes.agencySearch) return AgencyModule().generateRoute(s);
                        return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
                      },
                      home: const SearchForAgencyScreen(),
                    ),
              ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> back(WidgetTester t) async {
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  const blue = {'id': 7, 'name': 'Blue Agency', 'image': '', 'bio': '', 'total_members': 3};

  Finder retry() => find.descendant(of: find.byType(AppErrorView), matching: find.byType(AppButton));

  testWidgets('no agency on the server: the panel says so and its button opens the search by ID', (t) async {
    await install(_Server());
    final pushed = <String>[];
    await pump(t, pushed: pushed);
    expect(find.text(AgencyStrings.noAgenciesYet), findsOneWidget, reason: 'Dina 11-18: the page stayed empty with no word');
    expect(find.text(AgencyStrings.noAgenciesYetHint), findsOneWidget);
    expect(find.text(AgencyStrings.createAgency), findsOneWidget, reason: 'creating one is still the page\'s own button');
    await t.tap(find.text(AgencyStrings.findAgency));
    await t.pump();
    await t.pump();
    expect(pushed.where((n) => n != '/'), [AgencyRoutes.agencySearch], reason: 'the join is the existing search by ID, no new page');
  });

  // Loay 11-21: the search empties the shared bloc (ResetAgencyEvent) when it opens; back on the list the page was blank again.
  for (final door in ['panel button', 'app bar search']) {
    testWidgets('back from the search opened by the $door: the list is asked again and drawn', (t) async {
      await install(_Server());
      await pump(t, realSearch: true);
      await t.tap(door == 'panel button' ? find.text(AgencyStrings.findAgency) : find.byIcon(Icons.search));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final before = server.calls.length;
      await back(t);
      expect(server.calls.length, before + 1);
      expect(server.calls.last, 'keyword= page=1', reason: 'the whole list from its first page, not the last query of the search');
      expect(find.text(AgencyStrings.noAgenciesYet), findsOneWidget);
    });
  }

  // owner 11-22: a BD's invitation to open an agency waits above this page for a user who has none - the page draws what is in its place
  // (Loay: a grep of the source let a SizedBox in its stead live)
  testWidgets('the page draws what a feature put in its place above the list, with the list under it', (t) async {
    Places.clearPlace(joinListTopPlace);
    addTearDown(() => Places.clearPlace(joinListTopPlace));
    Places.register(joinListTopPlace, PlaceEntry(id: 'qa.join_list', data: {'builder': (BuildContext _) => const Text('QA-PLACE-CARD')}));
    await install(_Server(agencies: [blue]));
    await pump(t);
    expect(find.text('QA-PLACE-CARD'), findsOneWidget);
    expect(find.text('Blue Agency'), findsOneWidget, reason: 'the list is still drawn under it');
    expect(t.getTopLeft(find.text('QA-PLACE-CARD')).dy, lessThan(t.getTopLeft(find.text('Blue Agency')).dy), reason: 'above the list');
  });

  // owner 11-22 (s4): the agency's picture wore its owner's VIP frame - "not logical at all". A frame is a person's: the row draws none
  testWidgets('an agency whose owner wears a frame is drawn without it', (t) async {
    await install(_Server(agencies: [
      {...blue, 'owner': {'id': 9, 'uid': '9', 'name': 'Owner', 'image': '', 'frame': 'https://x/vip-frame.png', 'frame_type': 'image'}},
    ]));
    await pump(t);
    expect(find.text('Blue Agency'), findsOneWidget);
    final picture = find.byType(UserImage);
    expect(picture, findsOneWidget);
    expect(t.widget<UserImage>(picture).overlay, isNull, reason: "the owner's frame is not the agency's");
    expect(find.byWidgetPredicate((w) => w is ImageViewWidget && w.url == 'https://x/vip-frame.png'), findsNothing);
  });

  testWidgets('the next page coming back empty keeps the list (not the empty panel)', (t) async {
    await install(
      _Server(
        pages: {
          '1': [blue],
          '2': [],
        },
      ),
    );
    await pump(t);
    expect(find.text('Blue Agency'), findsOneWidget);
    di<AgencySearchBloc>().add(const FetchRegularAgencyEvent(id: '', isLoadMore: true));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(server.calls.last, 'keyword= page=2');
    expect(find.text('Blue Agency'), findsOneWidget);
    expect(find.text(AgencyStrings.noAgenciesYet), findsNothing);
  });

  // Loay 11-21 (backlog P3): the search by ID and the list under it scrolled one controller; with both open it had two positions and the search never
  // asked its next page. Each page now owns its own.
  group('load more', () {
    final page1 = [for (var i = 1; i <= 20; i++) {'id': i, 'name': 'Agency $i', 'image': '', 'bio': '', 'total_members': 1}];
    _Server twoPages() => _Server(pages: {'1': page1, '2': []}, lastPage: 2);
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> toBottom(WidgetTester t, Finder page) async {
      await t.drag(find.descendant(of: page, matching: find.byType(Scrollable)).first, const Offset(0, -5000));
      await settle(t);
    }

    testWidgets('the search by ID, open over the list: its scroll to the bottom asks its next page', (t) async {
      await install(twoPages());
      await pump(t, realSearch: true);
      await t.tap(find.byIcon(Icons.search));
      await settle(t);
      await t.enterText(find.descendant(of: find.byType(AgencySearch), matching: find.byType(TextField)), '12');
      await settle(t);
      expect(find.descendant(of: find.byType(AgencySearch), matching: find.text('Agency 1')), findsOneWidget);
      await toBottom(t, find.byType(AgencySearch));
      expect(server.calls.last, 'keyword=12 page=2', reason: "the search shared the list's controller: two positions, no load-more");
    });

    testWidgets('the list alone: its scroll to the bottom asks its next page', (t) async {
      await install(twoPages());
      await pump(t);
      await toBottom(t, find.byType(SearchForAgencyScreen));
      expect(server.calls.last, 'keyword= page=2');
    });

    // Loay 11-21: a next page that failed was the error panel over the whole list (and Create Agency went with it)
    testWidgets('a next page that fails keeps the list, with a retry under it that asks the same page again', (t) async {
      await install(_Server(pages: {'1': page1, '2': [{'id': 21, 'name': 'Agency 21', 'image': '', 'bio': '', 'total_members': 1}]}, lastPage: 2, failPages: {'2'}));
      await pump(t);
      await toBottom(t, find.byType(SearchForAgencyScreen));
      expect(server.calls.last, 'keyword= page=2');
      expect(find.byType(AppErrorView), findsNothing, reason: 'the list stays on the screen');
      expect(find.text('Agency 20'), findsOneWidget);
      expect(find.byKey(SearchForAgencyScreen.createKey), findsOneWidget, reason: 'the list is there: creating one is still on offer');

      final asked = server.calls.length;
      await toBottom(t, find.byType(SearchForAgencyScreen));
      expect(server.calls.length, asked, reason: 'after a failure only the retry asks again, not every scroll');
      expect(find.byKey(AgencyMoreRow.retryKey), findsOneWidget, reason: 'the retry is the row under the list');

      server.failPages.clear();
      await t.ensureVisible(find.byKey(AgencyMoreRow.retryKey));
      await t.pump();
      await t.tap(find.byKey(AgencyMoreRow.retryKey));
      await settle(t);
      expect(server.calls.last, 'keyword= page=2', reason: 'the page that failed, not the one after it');
      await toBottom(t, find.byType(SearchForAgencyScreen));
      expect(find.text('Agency 21'), findsOneWidget);
      expect(find.byKey(AgencyMoreRow.retryKey), findsNothing);
    });

    testWidgets('the search by ID: a next page that fails keeps the results, with the retry under them', (t) async {
      await install(_Server(pages: {'1': page1, '2': []}, lastPage: 2, failPages: {'2'}));
      await pump(t, realSearch: true);
      await t.tap(find.byIcon(Icons.search));
      await settle(t);
      await t.enterText(find.descendant(of: find.byType(AgencySearch), matching: find.byType(TextField)), '12');
      await settle(t);
      await toBottom(t, find.byType(AgencySearch));
      expect(server.calls.last, 'keyword=12 page=2');
      expect(find.descendant(of: find.byType(AgencySearch), matching: find.byType(AppErrorView)), findsNothing);
      expect(find.descendant(of: find.byType(AgencySearch), matching: find.text('Agency 20')), findsOneWidget);
      await toBottom(t, find.byType(AgencySearch));
      expect(server.calls.last, 'keyword=12 page=2', reason: 'no second call while it failed');
      expect(find.descendant(of: find.byType(AgencySearch), matching: find.byKey(AgencyMoreRow.retryKey)), findsOneWidget);

      // Loay 11-21 (A8): a new query is a new list - the old failure's retry goes, and its own next page is asked by the scroll
      server.failPages.clear();
      await t.enterText(find.descendant(of: find.byType(AgencySearch), matching: find.byType(TextField)), '13');
      await settle(t);
      expect(server.calls.last, 'keyword=13 page=1');
      expect(find.byKey(AgencyMoreRow.retryKey), findsNothing, reason: "the failure was the old query's");
      // the new results are as long as the old ones and the list kept its place at the end: up a little, then to the end again
      await t.drag(find.descendant(of: find.byType(AgencySearch), matching: find.byType(Scrollable)).first, const Offset(0, 300));
      await settle(t);
      await toBottom(t, find.byType(AgencySearch));
      expect(server.calls.last, 'keyword=13 page=2', reason: 'the scroll asks the new query its next page');
      expect(find.byKey(AgencyMoreRow.retryKey), findsNothing);
    });

    testWidgets("the list's failed next page does not follow it into the search by ID", (t) async {
      await install(_Server(pages: {'1': page1, '2': []}, lastPage: 2, failPages: {'2'}));
      await pump(t, realSearch: true);
      await toBottom(t, find.byType(SearchForAgencyScreen));
      await toBottom(t, find.byType(SearchForAgencyScreen));
      expect(find.byKey(AgencyMoreRow.retryKey), findsOneWidget);
      await t.tap(find.byIcon(Icons.search));
      await settle(t);
      expect(find.descendant(of: find.byType(AgencySearch), matching: find.byKey(AgencyMoreRow.retryKey)), findsNothing,
          reason: 'the search opens empty, with no retry of a list it did not ask');
    });

    testWidgets("back from the search: the list's own scroll still asks its next page", (t) async {
      await install(twoPages());
      await pump(t, realSearch: true);
      await t.tap(find.byIcon(Icons.search));
      await settle(t);
      await back(t);
      expect(server.calls.last, 'keyword= page=1');
      await toBottom(t, find.byType(SearchForAgencyScreen));
      expect(server.calls.last, 'keyword= page=2', reason: "closing the search must not take the list's listener with it");
    });
  });

  // Loay 11-21: the search by ID that found nothing said the old "No Agency Data Now."
  testWidgets('the search by ID that finds nothing says no agency has this ID', (t) async {
    await install(_Server());
    await pump(t, realSearch: true);
    await t.tap(find.byIcon(Icons.search));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.enterText(find.descendant(of: find.byType(AgencySearch), matching: find.byType(TextField)), '999');
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(server.calls.last, 'keyword=999 page=1');
    expect(find.descendant(of: find.byType(AgencySearch), matching: find.text(AgencyStrings.noAgencyWithId)), findsOneWidget);
    expect(find.descendant(of: find.byType(AgencySearch), matching: find.text(AgencyStrings.checkIdAndRetry)), findsOneWidget);
    expect(find.text(AgencyStrings.noAgencyDataNowTitle), findsNothing);
  });

  // Khaled 11-21: the rows were painted in the page's own colour (246,248,252 light, 11,18,33 dark): from the 8th one on, where the page's gradient
  // ends in that colour, a row had no card left. Each row is the kit's card surface with its hairline now.
  for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('every agency row is a card that stands off the page (${theme.name})', (t) async {
      AppThemeMode.setForTest(theme);
      ConstantsManager.colorsNotifier.value++;
      await install(_Server(agencies: [blue]));
      await pump(t);
      final row = t.widget<Container>(find.descendant(of: find.byType(SearchItemWidget), matching: find.byType(Container)).first);
      final box = row.decoration! as BoxDecoration;
      expect(box.color, ColorManager.surfaceCardColor, reason: "the kit's card surface");
      expect(box.color, isNot(ColorManager.scaffoldBg), reason: 'not the page colour the gradient ends in');
      final edge = (box.border! as Border).top.color;
      expect(edge, AppRole.border, reason: "the kit's hairline, not a transparent edge");
      expect(edge.a, greaterThan(0));
    });
  }

  testWidgets('a pull on the empty panel asks the whole list again', (t) async {
    await install(_Server());
    await pump(t);
    final before = server.calls.length;
    await t.fling(find.text(AgencyStrings.noAgenciesYet), const Offset(0, 400), 1000);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(server.calls.length, before + 1);
    expect(server.calls.last, 'keyword= page=1');
  });

  testWidgets('agencies on the server: the list, not the panel', (t) async {
    await install(_Server(agencies: [blue]));
    await pump(t);
    expect(find.text('Blue Agency'), findsOneWidget);
    expect(find.text(AgencyStrings.noAgenciesYet), findsNothing);
    // Khaled 11-21: Create Agency is the kit's floating button (accent and its ink from the theme), not a raw one with its own colours
    expect(find.descendant(of: find.byKey(SearchForAgencyScreen.createKey), matching: find.byType(AppFab)), findsNothing);
    expect(t.widget(find.byKey(SearchForAgencyScreen.createKey)), isA<AppFab>());
  });

  testWidgets('a failed load is the error panel, and its retry asks the server again', (t) async {
    await install(_Server(status: 500));
    await pump(t);
    expect(find.byType(AppErrorView), findsOneWidget);
    expect(find.text(AgencyStrings.noAgenciesYet), findsNothing);
    expect(find.text(AgencyStrings.createAgency), findsNothing, reason: 'creating asks the same server: hidden while the list failed (Khaled 11-21)');
    final before = server.calls.length;
    await t.tap(retry());
    await t.pump(const Duration(milliseconds: 300));
    expect(server.calls.length, before + 1, reason: 'the error panel had no way out but leaving the page');
  });

  testWidgets('no connection: the offline panel, no Create Agency, and its retry asks the server again', (t) async {
    await install(_Server(offline: true));
    await pump(t);
    expect(find.byWidgetPredicate((w) => w is AppErrorView && w.offline), findsOneWidget, reason: 'a lost connection said as one, not as a server failure');
    expect(find.text(AgencyStrings.createAgency), findsNothing, reason: 'creating asks the same server: hidden while offline (Loay 11-21, N6)');
    final before = server.calls.length;
    await t.tap(retry());
    await t.pump(const Duration(milliseconds: 300));
    expect(server.calls.length, before + 1);
  });

  testWidgets('a load that never answers stops at ${_cap.inSeconds} s on the error panel', (t) async {
    await install(_Server(hold: true));
    await pump(t);
    expect(find.byType(AppLoading), findsOneWidget);
    await t.pump(_cap - const Duration(seconds: 1));
    expect(find.byType(AppErrorView), findsNothing, reason: 'still within its time');
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.byType(AppLoading), findsNothing);
    expect(find.byType(AppErrorView), findsOneWidget);
    expect(retry(), findsOneWidget);
  });

  group('pictures', () {
    for (final lang in ['en', 'ar']) {
      for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
        for (final kind in ['empty', 'error', 'more_failed']) {
          testWidgets('$kind ${theme.name} $lang', (t) async {
            if (lang == 'ar') {
              Localization.load(const Locale('ar'), translations: Translations(translationsOf('ar')));
              await t.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'ar'));
            }
            AppThemeMode.setForTest(theme);
            ConstantsManager.colorsNotifier.value++;
            await install(switch (kind) {
              'empty' => _Server(),
              'error' => _Server(status: 503),
              // a next page that failed: the list stays, with the retry under its last row (Loay 11-21)
              _ => _Server(
                  pages: {'1': [for (var i = 1; i <= 12; i++) {'id': i, 'name': 'Agency $i', 'image': '', 'bio': '', 'total_members': i}]},
                  lastPage: 2,
                  failPages: {'2'},
                ),
            });
            // shadows as a phone draws them: the test draws an elevation as a hard black ring (debugDisableShadows), which read as a dark
            // border around Create Agency (Khaled 11-21)
            debugDisableShadows = false;
            addTearDown(() => debugDisableShadows = true);
            final key = GlobalKey();
            await pump(t, rtl: lang == 'ar', key: key);
            if (kind == 'more_failed') {
              for (var round = 0; round < 2; round++) {
                await t.drag(find.descendant(of: find.byType(SearchForAgencyScreen), matching: find.byType(Scrollable)).first, const Offset(0, -5000));
                for (var i = 0; i < 6; i++) {
                  await t.pump(const Duration(milliseconds: 100));
                }
              }
              expect(find.byKey(AgencyMoreRow.retryKey), findsOneWidget);
            }
            t.takeException();
            await expectLater(find.byKey(key), matchesGoldenFile('goldens/agency_list_${kind}_${theme.name}_$lang.png'));
            debugDisableShadows = true;
          }, skip: lang == 'ar' && _server == null);
        }
      }
    }
  });
}
