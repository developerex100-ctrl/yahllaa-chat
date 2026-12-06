// Owner 11-24: the header of every inner page is the theme's (its gradient and its ink, as the home and the profile wear it), and no page has a
// colour of its own. The Agency Center drew its bar inside its scroll view (a sliver): under a named theme the bar's gradient fill asks for all the
// height it is given, and a sliver gives an infinite one, so the page broke on every named theme (Taha 11-24). Its bar is the page's top bar now.
// The agency wallet's bar was the accent colour with white words, and the personal salary's wrote the page's text colour on its title: both
// are the theme's header now, their words in its ink. Light and dark, on every named theme.
import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/ui/theme_header.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/core/user_data/user_data_repository.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/all_targets_screen/view/all_targets_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/agency_wallet_log_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_log_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/widgets/agency_setting_screen.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/agency_search.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/search_for_agency_screen.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

import '../wallet/wallet_walk_harness.dart' as walk;

const _themes = [themePaletteMico, themePaletteSnapy, themePaletteNuo, themePaletteNaqi, themePaletteAsri, themePaletteZujaji];

/// The page's own top bar: the AppBar that [page] holds. The theme's ONE header (ThemeHeader) is painted behind the page and the bar is see-through
/// over it, so the bar has no fill of its own.
AppBar _bar(WidgetTester tester, Finder page) {
  expect(find.byType(ThemeHeader), findsOneWidget, reason: 'the header behind the page is the theme header');
  expect(find.byKey(const ValueKey('page_header_fill')), findsNothing, reason: 'the bar paints no second header over it');
  return tester.widget<AppBar>(find.descendant(of: page, matching: find.byType(AppBar)).first);
}

/// Every error the framework reported while [body] ran (a layout that asks for an infinite height is one).
Future<List<FlutterErrorDetails>> _errorsOf(Future<void> Function() body) async {
  final errors = <FlutterErrorDetails>[];
  final was = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await body();
  } finally {
    FlutterError.onError = was;
  }
  return errors;
}

bool _isInfiniteHeight(FlutterErrorDetails e) {
  final text = e.exceptionAsString();
  return text.contains('infinite') || text.contains('BoxConstraints forces') || text.contains('RenderBox was not laid out');
}

// ── the Agency Center (over the wallet walks' fake server) ─────────────────────────────────────────────────────────────────────────────────

void _signInOwner() {
  MyDataModel.getInstance().clearInstance();
  MyDataModel.fromJson({
    'id': 3,
    'name': 'Sara',
    'uid': '1234567',
    'bio': '',
    'profile': {'joined_at': '2026-01-02'},
    'user_types': [1, 2],
    'agency': {'id': 14, 'name': 'QA Agency Cairo', 'status': 1, 'image': '', 'member_count': 1},
  });
}

void _installAgencies() {
  final di = GetIt.instance;
  di.registerLazySingleton<UserDataRepository>(() => UserDataRepositoryImp(dioFactory: di()));
  di.registerLazySingleton(() => FetchMyDataUseCase(repository: di()));
  di.registerLazySingleton(() => FetchUserDataUseCase(repository: di()));
  di.registerLazySingleton(() => FetchUserDataBloc(di(), di()));
  AgencyModule().registerDependencies(di);
}

// ── the agency wallet (its own small server) ─────────────────────────────────────────────────────────────────────────────────────────────

class _Factory implements DioFactory {
  _Factory(this._dio);
  final Dio _dio;

  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParameters,
          Options? options,
          Map<String, dynamic>? headers,
          bool forceRefresh = false,
          Duration? cacheDuration,
          ProgressCallback? onSendProgress,
          CancelToken? cancelToken}) =>
      _dio.get(path, queryParameters: queryParameters, options: options);

  @override
  Future<Response<dynamic>> post(String path,
          {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      _dio.post(path, data: data, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The agency's details hold 100 dollars; anything else is an empty list.
class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.uri.path;
    final Object body = path.contains('agencies/details/')
        ? {'message': '', 'data': {'wallet_balance': 100}}
        : {'message': '', 'data': <dynamic>[]};
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Me extends FetchUserDataBloc {
  _Me() : super(_NoMyData(), _NoUserData()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(reqState: RequestState.loaded, userEntity: MyDataModel.fromJson({'id': 77, 'name': 'Omar Owner', 'uid': '500077', 'agency': {'id': 12, 'name': 'Nile'}})));
  }
}

class _NoMyData implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoUserData implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The frame the pages are drawn in, read back as pixels by [_pixelAt].
final GlobalKey _frame = GlobalKey();

/// The colour the frame shows at [at] (logical pixels, the frame is drawn at ratio 1).
Future<Color> _pixelAt(WidgetTester t, Offset at) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  final image = (await t.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
  final bytes = (await t.runAsync(() => image.toByteData(format: ImageByteFormat.rawRgba)))!;
  final i = (at.dy.round() * image.width + at.dx.round()) * 4;
  return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
}

/// Najla 11-25: an ink on the band is right only if it reads on the pixels it is drawn over (3:1, a large icon and a bar title): the band
/// colour under the bar at [inBar] (a point of the bar where nothing is drawn), measured, not assumed. Mico is the one exception the owner
/// decided (11-24: "the words on the header are like MICO exactly"): white on its strip, 1.85 to 2.93:1 measured on the real MICO, pinned by
/// app_top_bar_test and mico_band.dart; there the floor is that measured range, not 3:1.
Future<void> _readsOnTheBand(WidgetTester t, Color ink, Offset inBar, String what, {required String theme}) async {
  final under = await _pixelAt(t, inBar);
  final floor = theme == themePaletteMico ? 1.85 : 3.0;
  expect(ColorManager.contrastRatio(ink, under), greaterThanOrEqualTo(floor), reason: '$what under $theme: $ink over the band pixel $under');
}

/// The wallet page ([isMySalary] false: the agency's wallet, true: the personal salary) over a first page, as the app pushes it.
Future<void> _openWallet(WidgetTester t, Brightness mode, {required bool isMySalary}) => _openPage(t, mode, () => WithdrawScreen(isMySalary: isMySalary));

/// [page] pushed over a first page, as the app pushes it, over a server that answers the agency's details and an empty list for anything else.
Future<void> _openPage(WidgetTester t, Brightness mode, Widget Function() page) async {
  await GetIt.instance.reset();
  GetIt.instance.registerSingleton<DioFactory>(_Factory(Dio()..httpClientAdapter = _Server()));
  AgencyModule().registerDependencies(GetIt.instance);
  GetIt.instance.registerSingleton<FetchUserDataBloc>(_Me());
  AppThemeMode.setForTest(mode == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light);
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => MaterialApp(
      builder: (context, child) => RepaintBoundary(key: _frame, child: child!),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page())),
              child: const Text('agency page'),
            ),
          ),
        ),
      ),
    ),
  ));
  di<InformationAgencyBloc>().add(InformationAgencyEvent(month: '11', year: '2026', agencyId: '12'));
  await t.tap(find.text('agency page'));
  await _settle(t);
  t.takeException();
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('agency_theme_header_hive').path));
  setUp(() {
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
  });
  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    MyDataModel.getInstance().clearInstance();
    await GetIt.instance.reset();
  });

  for (final id in _themes) {
    for (final mode in [Brightness.light, Brightness.dark]) {
      testWidgets('the Agency Center under $id (${mode.name}) opens, and its bar is the page top bar in the theme header', (tester) async {
        walk.walkSetUp();
        addTearDown(walk.walkTearDown);
        walk.answers['GET /agencies/details/14'] = {
          'id': 14,
          'name': 'QA Agency Cairo',
          'img': 'https://test.invalid/a.png',
          'bio': 'We sing',
          'user_agency_status': 1,
          'owner': {'id': 3, 'name': 'Sara', 'uid': '1234567', 'image': ''},
        };
        _signInOwner();
        _installAgencies();
        Look.apply({themesPalettePoint: id});

        final errors = await _errorsOf(() async {
          await walk.pumpWalk(tester, const Scaffold(body: Text('the profile')), dark: mode == Brightness.dark, ratio: 1);
          // pumpWalk puts the look's brightness in force; the theme stays the one applied above
          unawaited(walk.walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const AgencyManagerScreen())));
          await walk.settle(tester);
        });

        expect(errors.where(_isInfiniteHeight).map((e) => e.exceptionAsString()).toList(), isEmpty, reason: 'Taha 11-24: the bar in a sliver asked for an infinite height');
        final page = find.byType(AgencyManagerScreen);
        expect(find.descendant(of: page, matching: find.byType(FirstTabManagerScreen)), findsOneWidget, reason: 'the Agency Center itself, drawn');

        final screenScaffold = tester.widget<Scaffold>(find.descendant(of: page, matching: find.byType(Scaffold)).first);
        expect(screenScaffold.appBar, isA<AppBarWidget>(), reason: 'the bar is the page top bar, not a sliver of the scroll view');
        expect(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(AppBar)), findsNothing);

        final bar = _bar(tester, page);
        expect(bar.foregroundColor, themeColors(mode)!.onHeader);
        final settings = find.descendant(of: page, matching: find.byKey(const ValueKey('agency_center_settings')));
        expect(settings, findsOneWidget, reason: 'the owner has the settings action');
        expect(tester.widget<Icon>(find.descendant(of: settings, matching: find.byIcon(Icons.settings))).color, themeColors(mode)!.onHeader,
            reason: 'its icon in the header ink, not the page text colour');
      });

      testWidgets('the agency wallet under $id (${mode.name}): the theme header, its two lines in the theme ink', (tester) async {
        Look.apply({themesPalettePoint: id});
        await _openWallet(tester, mode, isMySalary: false);

        final page = find.byType(WithdrawScreen);
        final bar = _bar(tester, page);
        expect(bar.backgroundColor, Colors.transparent, reason: 'no accent colour of its own (it was ColorManager.primary)');
        final title = tester.widget<Text>(find.descendant(of: find.byType(AppBar), matching: find.text(AgencyStrings.withdrawingTheAgencySalary.tr())));
        expect(title.style?.color, themeColors(mode)!.onHeader);
      });

      testWidgets('the personal salary under $id (${mode.name}): the theme header, its title in the theme ink', (tester) async {
        Look.apply({themesPalettePoint: id});
        await _openWallet(tester, mode, isMySalary: true);

        final page = find.byType(WithdrawScreen);
        _bar(tester, page);
        final title = tester.widget<Text>(find.descendant(of: find.byType(AppBar), matching: find.text(AgencyStrings.withdrawMySalary.tr())));
        expect(title.style?.color, themeColors(mode)!.onHeader, reason: 'it wrote the page text colour on the header');
      });
    }
  }

  // the three record and target pages (Hosny's list, B): a no-op page colour and the page's text colour written on the title, both gone
  final records = <String, (Widget Function(), Type, String)>{
    'the targets': (() => const AllTargetsScreen(), AllTargetsScreen, AgencyStrings.targets),
    'the agency wallet record': (() => const AgencyWalletLogScreen(), AgencyWalletLogScreen, AgencyStrings.agencyWalletRecord),
    'the wallet record': (() => const WalletLogScreen(), WalletLogScreen, AgencyStrings.walletRecord),
  };
  for (final id in _themes) {
    for (final mode in [Brightness.light, Brightness.dark]) {
      records.forEach((name, spec) {
        final (page, type, key) = spec;
        testWidgets('$name under $id (${mode.name}): the theme header, its title in the theme ink at the shared bar size', (tester) async {
          Look.apply({themesPalettePoint: id});
          await _openPage(tester, mode, page);

          final bar = _bar(tester, find.byType(type));
          expect(bar.backgroundColor, Colors.transparent);
          final title = tester.widget<Text>(find.descendant(of: find.byType(AppBar), matching: find.text(key.tr())));
          expect(title.style?.color, themeColors(mode)!.onHeader);
          final shared = themeColors(mode)!.headerTitleSize ?? Theme.of(tester.element(find.byType(AppBar))).textTheme.titleMedium!.fontSize;
          expect(title.style?.fontSize, shared, reason: 'no title size of the page: the shared bar sets it');
        });
      });
    }
  }

  test('no agency bar keeps a colour, a title colour or an icon colour of its own', () {
    final wallet = File('lib/src/features/agency/presentation/host_agency/view/component/withdraw/withdraw_screen.dart').readAsStringSync();
    expect(wallet, isNot(contains('backgroundColor: ColorManager.primary')));
    expect(wallet, isNot(contains('iconColor: AppRole.onDark')));
    final center = File('lib/src/features/agency/presentation/host_agency/view/component/agency_manager_screen/view/agency_manager_screen.dart').readAsStringSync();
    expect(center, isNot(contains('SliverToBoxAdapter(\n                        child: AppBarWidget(')));
    expect(center, contains('appBar: AppBarWidget('));
  });

  // ── the two pages drawn over the header band, and the settings bar's Record (owner 11-24, Hosny's band and AppButtonVariant.bar 11-25) ──
  // The band follows the named theme now: what a page draws on it (the transparent bar's back chevron, title and search icon) takes the
  // band's ink (PageHeaderPaint.onBand), and a button on a bar is AppButtonVariant.bar (the bar's ink). asri has a dark header, snapy a
  // light one, mico its own strip.
  for (final id in [themePaletteAsri, themePaletteSnapy, themePaletteMico]) {
    for (final mode in [Brightness.light, Brightness.dark]) {
      testWidgets('the agencies list under $id (${mode.name}): its back chevron, title and search icon in the band ink', (tester) async {
        Look.apply({themesPalettePoint: id});
        await _openPage(tester, mode, () => const SearchForAgencyScreen());

        final ink = themeColors(mode)!.onHeader;
        final page = find.byType(SearchForAgencyScreen);
        expect(tester.widget<BackChevron>(find.descendant(of: page, matching: find.byType(BackChevron))).color, ink);
        final title = tester.widget<Text>(find.descendant(of: find.byType(AppBar), matching: find.text(AgencyStrings.agencies.tr())));
        expect(title.style?.color, ink, reason: 'it was the page text colour on the band');
        final search = find.descendant(of: find.byKey(const ValueKey('agency_list_search')), matching: find.byIcon(Icons.search));
        expect(tester.widget<Icon>(search).color, ink);
        // the pixels under the bar, between the chevron and the title: the band the three are drawn on
        final bar = tester.getRect(find.descendant(of: page, matching: find.byType(AppBar)));
        await _readsOnTheBand(tester, ink, Offset(bar.left + 64, bar.center.dy), 'the chevron, title and search icon', theme: id);
      });

      testWidgets('the agency search under $id (${mode.name}): its back chevron in the band ink', (tester) async {
        Look.apply({themesPalettePoint: id});
        await _openPage(tester, mode, () => const AgencySearch());

        final ink = themeColors(mode)!.onHeader;
        expect(tester.widget<BackChevron>(find.descendant(of: find.byType(AgencySearch), matching: find.byType(BackChevron))).color, ink);
        // beside the chevron, before the search field starts: the band it is drawn on
        final chevron = tester.getRect(find.descendant(of: find.byType(AgencySearch), matching: find.byType(BackChevron)));
        await _readsOnTheBand(tester, ink, Offset(chevron.right + 4, chevron.center.dy), 'the back chevron', theme: id);
      });

      testWidgets('the agency settings under $id (${mode.name}): Record is a bar button in the header ink', (tester) async {
        Look.apply({themesPalettePoint: id});
        await _openPage(tester, mode, () => const AgencySettingScreen());

        final record = find.byKey(const ValueKey('agency_settings_record'));
        expect(record, findsOneWidget, reason: 'a member has one tab, the join requests, where Record shows');
        expect(tester.widget<AppButton>(record).variant, AppButtonVariant.bar);
        final label = tester.widget<Text>(find.descendant(of: record, matching: find.byType(Text)).first);
        expect(label.style?.color, themeColors(mode)!.onHeader, reason: 'the ghost button read the accent text on the theme header');
      });
    }
  }

  /// The two agency search pages are drawn over the header band (BackgroundImgWidget): their bar is transparent, and its inks are the band's.
  const overTheBand = {'agency_search.dart', 'search_for_agency_screen.dart'};

  /// The one value each colour may have on a bar over the band: transparent, and the band's ink.
  bool bandValue(String colour, String value) => switch (colour) {
        'backgroundColor:' => value == 'ColorManager.transparent',
        'iconColor:' => value == 'PageHeaderPaint.onBand',
        'titleStyle:' => value.contains('PageHeaderPaint.onBand'),
        _ => false,
      };

  test('every top bar of the agency feature leaves its colours to the theme header; the two band pages use the band ink only', () {
    final offenders = <String>[];
    final files = Directory('lib/src/features/agency').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      final source = file.readAsStringSync();
      for (final call in RegExp(r'(AppBarWidget|AppTopBar)\(').allMatches(source)) {
        // the arguments of this call, to its closing parenthesis
        var depth = 0;
        var end = call.end - 1;
        for (; end < source.length; end++) {
          if (source[end] == '(') depth++;
          if (source[end] == ')' && --depth == 0) break;
        }
        final args = source.substring(call.start, end);
        final line = '\n'.allMatches(source.substring(0, call.start)).length + 1;
        for (final colour in ['backgroundColor:', 'titleStyle:', 'iconColor:']) {
          for (final at in RegExp(RegExp.escape(colour)).allMatches(args)) {
            final rest = args.substring(at.end);
            final value = rest.substring(0, rest.contains('\n') ? rest.indexOf('\n') : rest.length).trim().replaceAll(RegExp(r',$'), '');
            if (!(overTheBand.contains(name) && bandValue(colour, value))) offenders.add('${file.path}:$line $colour $value');
          }
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
