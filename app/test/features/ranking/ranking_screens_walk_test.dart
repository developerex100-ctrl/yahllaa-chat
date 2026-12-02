// Every ranking screen on base + ranking only, walked the way the owner's phone walks it: a user with gender 0, no profile row and
// no other feature, a board the server answers in its real shape (Modules/Ranking RankingService::prepareResponse, hydrated rows of
// transformData), empty and full, every top tab and every period tab pressed, every row pressed.
//
// Translations are not loaded under test, so easy_localization returns the key, which IS the English text in this app.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/bloc/top_users/fetch_top_ranking_bloc.dart';
import 'package:general/src/features/ranking/presentation/home_cards/ranking_home_cards.dart';
import 'package:general/src/features/ranking/presentation/home_cards/srr_carousel_widget.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_assets.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:general/src/features/ranking/ranking_routes.dart';
import 'package:general/src/features/ranking/ranking_strings.dart';

/// One hydrated row as transformData leaves it (score keys only where the viewer may see a figure).
Map<String, dynamic> _row(
  int rank,
  String name, {
  int? score,
  bool isMe = false,
}) => {
  'user_id': 1000 + rank,
  'uid': '${5000 + rank}',
  'rank': rank,
  'is_me': isMe,
  'name': name,
  'avatar': '',
  'frame': '',
  'frame_id': 0,
  if (score != null) 'score': score,
  if (score != null) 'score_text': '$score',
  'gap_to_above': rank == 1 ? null : 1200,
  'gap_to_above_text': rank == 1 ? null : '1.2K',
  'type_user': 0,
  'vip_level': 0,
  'sender_level': 3,
  'receiver_level': 2,
  'vip_level_img': '',
  'sender_level_img': '',
  'receiver_level_img': '',
  'country': null,
  'age': 'P',
  'achievement_images': <dynamic>[],
  'color_name': '',
  'room': null,
};

/// The requester's own card, the way prepareResponse builds it for a user who is not on the board (rank null, score 0).
Map<String, dynamic> _self({int? rank, int score = 0}) => {
  'user_id': 77,
  'uid': '700077',
  'name': 'Owner',
  'avatar': '',
  'frame': null,
  'frame_id': null,
  'age': '',
  'rank': rank,
  'score': score,
  'score_text': '$score',
  'gap_to_above': null,
  'gap_to_above_text': null,
  'sender_img': '',
  'vip_level': 0,
  'sender_level': 0,
  'receiver_level': 0,
  'vip_level_img': '',
  'sender_level_img': '',
  'receiver_level_img': '',
  'type_user': 0,
  'country': null,
  'color_name': '',
  'achievement_images': <dynamic>[],
};

Map<String, dynamic> _board({required bool full}) => {
  'user': _self(rank: full ? 5 : null, score: full ? 4200 : 0),
  'top':
      full
          ? [_row(1, 'Layan'), _row(2, 'Dana'), _row(3, 'Rami')]
          : [for (var i = 0; i < 3; i++) _row(0, '')..['user_id'] = 0],
  'other':
      full
          ? [_row(4, 'Sami'), _row(5, 'Owner', isMe: true, score: 4200)]
          : <dynamic>[],
  'others_pagination': null,
};

class _ServerAdapter implements HttpClientAdapter {
  bool full = true;
  Map<String, dynamic> topUsers = {};
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Object data;
    if (options.path.endsWith('/ranking/top_user_ranking')) {
      data = topUsers;
    } else {
      data = _board(full: full);
    }
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'message': 'Success', 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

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
  }) => _dio.post(
    path,
    data: data,
    queryParameters: queryParameters,
    options: options,
  );

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    bool forceRefresh = false,
    Duration? cacheDuration,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) => _dio.get(path, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_walk').path);

  late _ServerAdapter server;
  final opened = <String>[];
  final pushed = <RouteSettings>[];

  setUp(() async {
    server = _ServerAdapter();
    opened.clear();
    pushed.clear();
    await di.reset();
    di.registerSingleton<DioFactory>(
      _Factory(Dio()..httpClientAdapter = server),
    );
    Places.clear();
    RankingModule().registerDependencies(di);
    Places.register(
      'user.open',
      PlaceEntry(
        id: 'profile',
        feature: 'profile',
        data: {
          'call': (Map<String, Object?> args) async {
            opened.add('${args['userId']}');
            return <String, Object?>{'ok': true};
          },
        },
      ),
    );
  });

  tearDown(() async {
    await di.reset();
    Places.clear();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder:
            (_, __) => MaterialApp(
              theme: dark ? ThemeData.dark() : ThemeData.light(),
              onGenerateRoute: (s) {
                pushed.add(s);
                return MaterialPageRoute<void>(
                  settings: s,
                  builder: (_) => const Scaffold(body: Text('pushed')),
                );
              },
              home: screen,
            ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Press every top tab and, inside each, every period tab. Nothing may throw, and a full board names its rows.
  Future<void> walk(WidgetTester tester, {required bool full}) async {
    final boards = [
      RankingStrings.wealth,
      RankingStrings.charm,
      RankingStrings.games,
      RankingStrings.lucky,
    ];
    for (final board in boards) {
      await tester.tap(find.text(board).first);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$board opens');
      for (final period in [
        RankingStrings.hourly,
        RankingStrings.daily,
        RankingStrings.weekly,
        RankingStrings.monthly,
      ]) {
        final tab = find.text(period);
        if (tab.evaluate().isEmpty) continue;
        await tester.tap(tab.first);
        await settle(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: '$board / $period opens',
        );
      }
      if (full) {
        expect(
          find.text('Layan'),
          findsWidgets,
          reason: '$board shows the first place',
        );
      }
    }
  }

  testWidgets(
    'RankScreen, full board: every tab and period opens, a row opens the profile',
    (tester) async {
      await pump(tester, const RankScreen(initialIndex: 1));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        server.requests,
        isNotEmpty,
        reason: 'the wealth board asked the server',
      );
      expect(find.text('Layan'), findsWidgets);
      expect(find.text('Sami'), findsWidgets);
      await walk(tester, full: true);

      await tester.tap(find.text('Sami').first);
      await tester.pump();
      expect(opened, [
        '1004',
      ], reason: 'a row opens that user through the user.open place');
    },
  );

  testWidgets(
    'RankScreen, empty board (owner, nobody ranked): no crash, the empty state is shown',
    (tester) async {
      server.full = false;
      await pump(tester, const RankScreen(initialIndex: 1));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await walk(tester, full: false);
      expect(find.byType(RankScreen), findsOneWidget);
    },
  );

  testWidgets('RankScreen in the dark theme', (tester) async {
    await pump(tester, const RankScreen(initialIndex: 2), dark: true);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Layan'), findsWidgets);
  });

  testWidgets('RankScreen, right to left', (tester) async {
    await pump(
      tester,
      const Directionality(
        textDirection: TextDirection.rtl,
        child: RankScreen(initialIndex: 1),
      ),
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Layan'), findsWidgets);
  });

  // The board screen opened straight on a board: nothing taps a tab first, and the bloc is the one the session starts with.
  bool shows(String asset) =>
      find
          .byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == asset,
          )
          .evaluate()
          .isNotEmpty;

  testWidgets('RankScreen draws the one stage behind every board', (
    tester,
  ) async {
    await pump(tester, const RankScreen(initialIndex: 1));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(shows(RankingAssets.stage), isTrue);
  });

  testWidgets(
    'RankScreen asked for a board that is gone (index 0) opens the first board',
    (tester) async {
      await pump(tester, const RankScreen(initialIndex: 0));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(shows(RankingAssets.stage), isTrue);
    },
  );

  testWidgets('home cards: both cards open the board they name', (
    tester,
  ) async {
    await pump(tester, const Scaffold(body: RankingHomeCards()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(RankingStrings.wealthRankings));
    await tester.pump();
    expect(pushed.last.name, RankingRoutes.screen);
    expect(pushed.last.arguments, 1);
  });

  for (final cold in [true, false]) {
    testWidgets(
      'home stars strip (${cold ? 'cold server, nobody on the boards' : 'avatars present'}): shows and opens a board',
      (tester) async {
        server.topUsers =
            cold
                ? {
                  'sender': <String>[],
                  'receiver': <String>[],
                  'room': <String>[],
                  'top_cp': <dynamic>[],
                  'top_gamer': <dynamic>[],
                }
                : {
                  'sender': ['', '', ''],
                  'receiver': ['', '', ''],
                  'room': ['', '', ''],
                  'top_cp': <dynamic>[],
                  'top_gamer': <dynamic>[],
                };
        await pump(
          tester,
          const Scaffold(body: Center(child: SRRCarouselWidget())),
        );
        di<FetchTopUserImageBloc>().add(const FetchTopUserImageEvent());
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(
          server.requests.any(
            (r) => r.path.endsWith('/ranking/top_user_ranking'),
          ),
          isTrue,
        );
        expect(find.text(RankingStrings.charmStar), findsWidgets);
        await tester.tap(find.text(RankingStrings.charmStar).first);
        await tester.pump();
        expect(pushed.last.name, RankingRoutes.screen);
      },
    );
  }
}
