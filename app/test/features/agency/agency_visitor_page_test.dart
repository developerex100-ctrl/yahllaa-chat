// The visitor's agency page (ShowHostsAgency), owner 11-27 design ("very good", item 56): the logo and name, the figures (members, managers, country),
// the bio, the management (owner and managers), the three stars drawn with rings and no frame picture, the rest as rows, the join button pinned under
// the page. Real data, never a sample: every figure here is read from the agency the page is given. The title is the server's Arabic word, not "Agency".
// The module runs as installed (its own blocs) over a server that answers nothing: the page reads what it is given.
// Pictures in `goldens/` (360x1075 at ratio 1, beside the design's preview-full.png): agency_visitor_<full|sparse>_ar.png. The Arabic is the server's own
// texts, read from the backend checkout named by I18N_SERVER_REPO (the pictures are skipped when it is unset). Make or renew them with:
// GENERATE_GOLDENS=1 I18N_SERVER_REPO=<backend> flutter test test/features/agency/agency_visitor_page_test.dart --update-goldens (on the server, where the goldens are made)
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/agency_routes.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/show_hosts_agency.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/visitor/agency_join_bar.dart';

import '../../support/golden_fonts.dart';
import '../../support/settle_cache_spaces.dart';
import '../../support/translation_files.dart';

class _Factory implements DioFactory {
  _Factory(this._dio);
  final Dio _dio;

  @override
  Future<Response<dynamic>> post(String path,
          {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      _dio.post(path, data: data, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server that answers nothing: the page is drawn from the agency it is given.
class _Silent implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      Future.value(ResponseBody.fromString('{}', 500));

  @override
  void close({bool force = false}) {}
}

final String? _server = Platform.environment['I18N_SERVER_REPO'];

StarEntity _star(int id, String name, String exp) => StarEntity(id: id, uid: '${4960000 + id}', name: name, image: '', exp: exp);

const _owner = AgencyOwnerEntity(id: 9, uid: '4964974', name: 'دينا', image: '');

final _full = AgenciesEntity(
  id: 5,
  name: 'QA Agency Cairo',
  image: '',
  agencyType: 'hosts ',
  totalMembers: 128,
  bio: 'وكالة مضيفين من القاهرة. بندعم المضيفين الجداد بتدريب يومي ومتابعة للأهداف الشهرية.',
  country: const TheCountryEntity(name: 'مصر', flag: ''),
  owner: _owner,
  admins: [for (var i = 1; i <= 7; i++) _star(i, 'مسؤول $i', '0')],
  stars: [
    _star(11, 'دينا', '128,400'),
    _star(12, 'ملك', '96,250'),
    _star(13, 'يوسف', '71,900'),
    _star(14, 'سلمى', '40,120'),
    _star(15, 'كريم', '22,800'),
  ],
  isJoinRequest: false,
);

/// An agency with no logo, no managers, no country, no bio and one star.
final _sparse = AgenciesEntity(
  id: 6,
  name: 'Nile Hosts',
  image: '',
  agencyType: '',
  totalMembers: 3,
  owner: _owner,
  admins: const [],
  stars: [_star(21, 'دينا', '5,000')],
  isJoinRequest: false,
);

void main() {
  late Directory tmp;

  setUpAll(() async {
    await loadGoldenFonts();
    tmp = Directory.systemTemp.createTempSync('agency_visitor');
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

  Future<void> useLanguage(WidgetTester t, String code) async {
    Localization.load(Locale(code), translations: Translations(translationsOf(code)));
    await t.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, code));
  }

  setUp(() async {
    Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));
    await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'en');
    await di.reset();
    di.registerSingleton<DioFactory>(_Factory(Dio()..httpClientAdapter = _Silent()));
    AgencyModule().registerDependencies(di);
  });

  tearDown(() => AppThemeMode.setForTest(null));

  Future<void> pump(WidgetTester t, AgenciesEntity agency, {bool rtl = false, GlobalKey? key, List<String>? pushed}) async {
    const size = Size(360, 1075);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(() => t.pumpWidget(const SizedBox()));
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: size,
          builder: (_, __) => AppLook(
            builder: (_, look) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: goldenTheme(look.theme),
              darkTheme: goldenTheme(look.theme),
              themeMode: look.themeMode,
              builder: (context, c) => Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'AppFont', fontFamilyFallback: ['NotoSansArabic']), child: c!),
              ),
              onGenerateRoute: (s) {
                pushed?.add('${s.name}:${s.arguments}');
                return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
              },
              home: ShowHostsAgency(agencyData: agency, isProfile: false),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the page is drawn from the agency it is given: its name, id, figures, bio, owner, managers and stars', (t) async {
    await pump(t, _full);
    expect(find.text('QA Agency Cairo'), findsOneWidget);
    expect(find.text('128'), findsOneWidget, reason: 'the members, from the server');
    expect(find.text('7'), findsOneWidget, reason: 'the managers: how many the server sent');
    expect(find.text('مصر'), findsOneWidget, reason: 'the country, from the server');
    expect(find.textContaining('وكالة مضيفين من القاهرة'), findsOneWidget, reason: 'the bio');
    expect(find.text('دينا'), findsWidgets, reason: 'the owner and the first star');
    for (final name in ['ملك', 'يوسف', 'سلمى', 'كريم']) {
      expect(find.text(name), findsOneWidget, reason: 'star $name');
    }
    expect(find.text('+4'), findsOneWidget, reason: 'seven managers: three faces and the rest as a count');
    for (final exp in ['128,400', '96,250', '71,900', '40,120', '22,800']) {
      expect(find.text(exp), findsNothing, reason: "rank without other people's numbers: no star's diamonds ($exp) on the visitor page");
    }
  });

  testWidgets('no frame picture and no animation: not one SVGA on the page', (t) async {
    await pump(t, _full);
    expect(find.byWidgetPredicate((w) => w.runtimeType.toString().toLowerCase().contains('svga')), findsNothing, reason: 'item 56a: no TOP frames');
  });

  testWidgets('what the server did not send is not drawn: no country, no bio, no managers row', (t) async {
    await pump(t, _sparse);
    expect(find.text('Nile Hosts'), findsOneWidget);
    expect(find.text(AgencyStrings.agencyCountryLabel), findsNothing, reason: 'no country: the figure is gone and the other two stretch');
    expect(find.text(AgencyStrings.aboutAgency), findsNothing, reason: 'no bio: no card');
    expect(find.text(AgencyStrings.agencyAdmins), findsNothing, reason: 'no managers: the row is hidden whole');
    expect(find.text(AgencyStrings.hostsAgencyType), findsNothing);
    expect(find.text(AgencyStrings.shippingAgencyType), findsNothing, reason: 'an empty type draws no chip');
    expect(find.text(AgencyStrings.waitingForStar), findsNWidgets(2), reason: 'one star: the second and the third place wait for one');
  });

  testWidgets('an agency with no star draws no stars section', (t) async {
    await pump(t, _sparse.copyWith(stars: const []));
    expect(find.text(AgencyStrings.agencyStars), findsNothing);
    expect(find.text(AgencyStrings.waitingForStar), findsNothing);
  });

  testWidgets('the type chip is read from the server word with its trailing space', (t) async {
    await pump(t, _full);
    expect(find.text(AgencyStrings.hostsAgencyType), findsOneWidget, reason: "the server answers 'hosts ' with a space");
    await pump(t, _full.copyWith(agencyType: 'shipping'));
    expect(find.text(AgencyStrings.shippingAgencyType), findsOneWidget);
  });

  testWidgets('"view all" opens the stars of the agency, with its id', (t) async {
    final pushed = <String>[];
    await pump(t, _full, pushed: pushed);
    await t.tap(find.text(AgencyStrings.viewAllStars));
    await t.pump();
    await t.pump();
    expect(pushed.where((n) => n != '/'), ['${AgencyRoutes.starsScreen}:5']);
  });

  // Taha 11-29: the agency's own people (roles 1, 2, 6) have no join button on their own agency's page
  for (final role in [1, 2, 6]) {
    testWidgets('a user of role $role is shown no join button', (t) async {
      MyDataModel.getInstance().clearInstance();
      MyDataModel.fromJson({'id': 3, 'name': 'Sara', 'uid': '1234567', 'bio': '', 'profile': {'joined_at': '2026-01-02'}, 'user_types': [role]});
      addTearDown(MyDataModel.getInstance().clearInstance);
      await pump(t, _full);
      expect(find.byType(AgencyJoinBar), findsNothing, reason: 'the owner and the managers do not join their own agency');
    });
  }

  testWidgets('a user with no agency role is shown the join button', (t) async {
    MyDataModel.getInstance().clearInstance();
    MyDataModel.fromJson({'id': 3, 'name': 'Sara', 'uid': '1234567', 'bio': '', 'profile': {'joined_at': '2026-01-02'}, 'user_types': <int>[]});
    addTearDown(MyDataModel.getInstance().clearInstance);
    await pump(t, _full);
    expect(find.byType(AgencyJoinBar), findsOneWidget);
  });

  testWidgets('exactly three stars: the podium alone, no rows and no "view all"; a fourth brings both', (t) async {
    await pump(t, _full.copyWith(stars: [for (final s in _full.stars!.take(3)) s]));
    expect(find.text(AgencyStrings.viewAllStars), findsNothing);
    expect(find.text('سلمى'), findsNothing);
    await pump(t, _full.copyWith(stars: [for (final s in _full.stars!.take(4)) s]));
    expect(find.text(AgencyStrings.viewAllStars), findsOneWidget);
    expect(find.text('سلمى'), findsOneWidget);
  });

  testWidgets('the managers row opens the managers of the agency, with its id', (t) async {
    final pushed = <String>[];
    await pump(t, _full, pushed: pushed);
    await t.tap(find.text(AgencyStrings.agencyAdmins));
    await t.pump();
    await t.pump();
    expect(pushed.where((n) => n != '/'), ['${AgencyRoutes.adminsScreen}:5']);
  });

  testWidgets('the join button is pinned under the page, and after the request it reads so and is closed', (t) async {
    await pump(t, _full);
    var bar = t.widget<AgencyJoinBar>(find.byType(AgencyJoinBar));
    expect(bar.requested, isFalse);
    expect(t.widget<AppButton>(find.byType(AppButton)).onPressed, isNotNull);
    await pump(t, _full.copyWith(isJoinRequest: true));
    bar = t.widget<AgencyJoinBar>(find.byType(AgencyJoinBar));
    expect(bar.requested, isTrue);
    expect(t.widget<AppButton>(find.byType(AppButton)).onPressed, isNull, reason: 'closed after the request');
    expect(find.text(AgencyStrings.joinRequest), findsOneWidget);
  });

  testWidgets('the last row is not under the join bar (room under the list)', (t) async {
    await pump(t, _full);
    final last = t.getBottomLeft(find.text('كريم')).dy;
    final bar = t.getTopLeft(find.byType(AgencyJoinBar)).dy;
    expect(last, lessThan(bar), reason: 'the join bar must not cover the last star');
  });

  testWidgets('dark: the page is drawn with no error', (t) async {
    AppThemeMode.setForTest(ThemeChoice.dark);
    ConstantsManager.colorsNotifier.value++;
    await pump(t, _full, rtl: true);
    expect(t.takeException(), isNull);
  });

  testWidgets('the title is the server word, in Arabic, not "Agency"', (t) async {
    await useLanguage(t, 'ar');
    await pump(t, _full, rtl: true);
    expect(find.text('الوكالة'), findsOneWidget, reason: 'the title was passed to the bar without .tr()');
    expect(find.text('Agency'), findsNothing);
    expect(find.text(AgencyStrings.aboutAgency.tr()), findsOneWidget);
    expect(find.text('نبذة عن الوكالة'), findsOneWidget);
    expect(find.text('إدارة الوكالة'), findsOneWidget);
    expect(find.text('عرض الكل'), findsOneWidget);
    expect(find.text('وكالة مضيفين'), findsOneWidget);
  }, skip: _server == null);

  group('pictures', () {
    for (final kind in ['full', 'sparse']) {
      testWidgets('$kind ar', (t) async {
        await useLanguage(t, 'ar');
        AppThemeMode.setForTest(ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        // shadows as a phone draws them (the join bar's)
        debugDisableShadows = false;
        addTearDown(() => debugDisableShadows = true);
        final key = GlobalKey();
        await pump(t, kind == 'full' ? _full : _sparse, rtl: true, key: key);
        t.takeException();
        await expectLater(find.byKey(key), matchesGoldenFile('goldens/agency_visitor_${kind}_ar.png'));
        debugDisableShadows = true;
      }, skip: _server == null || !_mayDraw('goldens/agency_visitor_${kind}_ar.png'));
    }
  });
}

/// The pictures are drawn on the server (Linux pixels) when the release is prepared, by the owner of the goldens lock: until a picture is in git its test is
/// skipped, not red; GENERATE_GOLDENS=1 runs it so --update-goldens can write it.
bool _mayDraw(String golden) => File('test/features/agency/$golden').existsSync() || Platform.environment['GENERATE_GOLDENS'] == '1';
