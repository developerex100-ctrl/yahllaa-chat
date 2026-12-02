// The podium of both skins counts a figure in the unit of its board: the coin, the heart, the room coin or the game pad stands beside the
// number, as it does on every row below. It was left out: the wrappers (TopThreeWidget, OldTopThreeWidget) had `isNeedSmallIcon` with no
// default and handed a `null` down, and an explicit null beats the default of the place widget under them (`true`), so the figure of
// a podium place stood alone while the same figure on the list was followed by its mark.
//
// Written with the app's own font: in a test that loads none every glyph is a square of one em, and "999.9M" would measure 84 where the
// phone's NotoSans measures 48, so the slot would be measured on a text that is not the app's.
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/games/presentation/home_actions/games_home_action.dart';
import 'package:general/src/features/games/presentation/menu/games_menu_entry.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_games_mark.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/ranking_assets.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';
import '../../support/settle_cache_spaces.dart';

Future<void> _appFont() async {
  final files = [for (final w in ['Regular', 'Medium', 'Bold']) File('assets/fonts/app/NotoSans-$w.ttf')];
  if (files.any((f) => !f.existsSync())) {
    throw StateError('the app font is not at assets/fonts/app: the slot would be measured on a font that is not the app\'s');
  }
  final loader = FontLoader('AppFont');
  for (final f in files) {
    loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await loader.load();
}

/// The four boards the podium is drawn for, with the unit mark each one writes after a figure (what `ItemRankTopThree` reads from its flags).
typedef _Board = ({String name, bool wealth, bool charm, String? icon});

final _boards = <_Board>[
  (name: 'wealth', wealth: true, charm: false, icon: RankingAssets.rankWealthIcon),
  (name: 'charm', wealth: false, charm: true, icon: RankingAssets.rankHeartIcon),
  (name: 'games', wealth: false, charm: false, icon: null),
];

/// The widest strings the one formatter (`compactFigure`) writes: three digits, a dot, a digit, and the widest of its letters (M), or the
/// last of them (Q). Dana (second) has a step to pass; Rami (third) is the reader, so his place says his total and the step as well.
const _widest = ['999.9M', '999.9Q'];

const _leader = UserTopEntity(userId: 11, name: 'Layan', avatar: '', standing: RankStanding(rank: 1));
const _second = UserTopEntity(
  userId: 12,
  name: 'Dana',
  avatar: '',
  standing: RankStanding(rank: 2, gapToAbove: 999900000, gapToAboveText: '999.9M'),
);
const _third = UserTopEntity(
  userId: 13,
  name: 'Rami',
  avatar: '',
  standing: RankStanding(rank: 3, isMe: true, score: 999900000000000000, scoreText: '999.9Q', gapToAbove: 999900000, gapToAboveText: '999.9M'),
);
const _podium = [_leader, _second, _third];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUpAll(() async {
    await _appFont();
    hiveDir = Directory.systemTemp.createTempSync('ranking_podium_hive_');
    Hive.init(hiveDir.path);
    await Hive.openBox(KeysManager.USER_BOX);
    await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'en');
  });

  tearDownAll(() async {
    await settleCacheSpaces();
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {
      // The temp folder is the OS's to clean.
    }
  });

  setUp(() {
    Places.clear();
    profileMenuEntries.clear();
    profileMenuEntries.register(gamesMenuEntry);
  });

  tearDown(profileMenuEntries.clear);

  /// The app's own theme (`AppLook`, as `app.dart` builds it) on the design size of `app.dart` (400x900), on a 400x900 frame: one design
  /// unit is one point. A podium is a part of a screen, so it goes in a scroll view; a screen goes in as it is.
  Future<void> pump(WidgetTester tester, Widget body, {bool rtl = false, bool screen = false, double width = 400, double scale = 1.0}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => AppLook(
          builder: (context, l) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: l.theme,
            darkTheme: l.theme,
            themeMode: l.themeMode,
            builder: (ctx, w) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(scale)), child: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!)),
            home: screen ? body : Scaffold(body: SingleChildScrollView(child: body)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// The previous skin's podium names scroll sideways when they do not fit: let the tree go so the loop ends before the test does.
  Future<void> letGo(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  }

  // The games board writes the one games icon (a RankGamesMark that holds the GamesIcon of the games feature); the others write their own picture.
  Finder markOf(_Board b) => b.icon == null ? find.byType(RankGamesMark) : find.byWidgetPredicate((w) => w is ImageWidget && w.image == b.icon);
  Finder figures() => find.byWidgetPredicate((w) => w is Text && _widest.contains(w.data));

  /// A text that is drawn whole: one line, no ellipsis, as wide as it wants to be.
  void expectWhole(WidgetTester tester, Finder text, String what) {
    final p = tester.renderObject<RenderParagraph>(text);
    expect(p.didExceedMaxLines, isFalse, reason: '$what is cut');
    final natural = TextPainter(text: p.text, textDirection: p.textDirection, textScaler: p.textScaler, maxLines: 1)..layout();
    expect(p.size.width, closeTo(natural.width, 0.6), reason: '$what is squeezed: ${p.size.width} of the ${natural.width} it needs');
  }

  /// Every figure of the podium is followed by its board's mark, on the same line, whole, and the pair stays inside the place's own card.
  /// Returns the width the widest pair takes.
  double expectMarkedFigures(WidgetTester tester, _Board b, {required Rect Function(int place) card}) {
    expect(tester.takeException(), isNull, reason: 'the podium draws with the widest figures');
    final texts = figures();
    expect(texts, findsNWidgets(3), reason: 'Dana\'s step, Rami\'s total and Rami\'s step');
    var widest = 0.0;
    for (var i = 0; i < 3; i++) {
      final text = texts.at(i);
      final figure = tester.widget<Text>(text).data;
      final line = find.ancestor(of: text, matching: find.byType(Row)).first;
      expect(find.descendant(of: line, matching: markOf(b)), findsOneWidget, reason: '${b.name}: the figure $figure has the mark of its board');
      expectWhole(tester, text, '${b.name}: figure $figure');
      final pair = tester.getRect(line);
      final place = i == 0 ? 1 : 2;
      final inside = card(place).inflate(0.5);
      expect(inside.contains(pair.topLeft) && inside.contains(pair.bottomRight), isTrue, reason: '${b.name}: the figure $figure and its mark ($pair) leave the card of place ${place + 1} ($inside)');
      if (pair.width > widest) widest = pair.width;
    }
    return widest;
  }

  // The previous skin: the card is the plate its text is written on (the leader has one too, and the places are in tree order).
  Rect oldCard(WidgetTester tester, int place) => tester.getRect(find.byKey(const ValueKey('old_podium_plate')).at(place));

  // What `rank_body.dart` and `old_rank_body.dart` hand the podium: the board's flags, and nothing about the mark.
  Widget oldPodium(_Board b) =>
      OldTopThreeWidget(usersEntity: _podium, imageRank: '', isPhoto: true, plate: RankingColors.oldBackgrounds[0], isWealth: b.wealth, isCharm: b.charm);

  for (final rtl in [false, true]) {
    for (final b in _boards) {
      // Right to left on two boards is enough: the row flips, the widths do not.
      if (rtl && b.name != 'wealth' && b.name != 'games') continue;
      final where = '${b.name}${rtl ? ', right to left' : ''}';

      testWidgets('previous skin, $where: every figure of the podium, the widest ones too, has the mark of its board and keeps on its plate', (tester) async {
        await pump(tester, oldPodium(b), rtl: rtl);
        final need = expectMarkedFigures(tester, b, card: (p) => oldCard(tester, p));
        final slot = oldCard(tester, 1).width;
        debugPrint('previous skin, $where: the widest figure with its mark takes ${need.toStringAsFixed(1)} of the ${slot.toStringAsFixed(1)} of the plate');
        expect(need, lessThanOrEqualTo(slot), reason: 'the pair is wider than the plate');
        expect(markOf(b), findsNWidgets(3), reason: 'a mark for each figure and none for "Top 1"');
        if (b.icon == null) {
          expect(find.descendant(of: markOf(b), matching: find.byType(GamesIcon)), findsNWidgets(3), reason: 'the games board draws the one games icon, not a picture of its own');
        }
        await letGo(tester);
      });
    }
  }

  testWidgets('previous skin: 99,999 on the step and the total at 360 wide and text x1.3 is drawn whole, inside its plate', (tester) async {
    final users = [
      _leader,
      UserTopEntity(userId: 12, name: 'Dana', avatar: '', standing: RankStanding.fromJson(const {'rank': 2, 'gap_to_above': 99999})),
      UserTopEntity(userId: 13, name: 'Rami', avatar: '', standing: RankStanding.fromJson(const {'rank': 3, 'is_me': true, 'score': 99999, 'gap_to_above': 99999})),
    ];
    await pump(
      tester,
      OldTopThreeWidget(usersEntity: users, imageRank: '', isPhoto: true, plate: RankingColors.oldBackgrounds[0], isWealth: true),
      width: 360,
      scale: 1.3,
    );
    expect(tester.takeException(), isNull, reason: 'overflow');
    final texts = find.text('99,999');
    expect(texts, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      expectWhole(tester, texts.at(i), '99,999 #$i');
      final r = tester.getRect(find.ancestor(of: texts.at(i), matching: find.byType(Row)).first);
      final card = oldCard(tester, i == 0 ? 1 : 2).inflate(0.5);
      expect(card.contains(r.topLeft) && card.contains(r.bottomRight), isTrue, reason: '99,999 #$i ($r) leaves its plate ($card)');
    }
    await letGo(tester);
  });

  // The mark is one sign, not a button: it does not ask `canPlay`, only whether the games feature is in and open.
  for (final closed in [true, false]) {
    testWidgets('games ${closed ? 'closed by the panel' : 'not registered'}: the podium still draws, the figures show, the mark is an empty box of its size and no games icon', (tester) async {
      final b = _boards.firstWhere((x) => x.name == 'games');
      if (closed) {
        AppFeatures.applyFromJson({'games': {'enabled': false}});
      } else {
        profileMenuEntries.clear();
      }
      addTearDown(AppFeatures.reset);
      await pump(tester, oldPodium(b));
      expect(tester.takeException(), isNull);
      expect(figures(), findsNWidgets(3), reason: 'the figures stay');
      expect(find.byType(RankGamesMark), findsNWidgets(3));
      expect(find.byType(GamesIcon), findsNothing, reason: 'no games icon while the feature is out or closed');
      final box = find.descendant(of: find.byType(RankGamesMark).first, matching: find.byType(SizedBox)).first;
      expect(tester.getSize(box), isNot(Size.zero), reason: 'the box keeps its size');
      await letGo(tester);
    });
  }

  testWidgets('a caller that says no to the mark still gets none (the agency\'s podium says it)', (tester) async {
    final b = _boards.first;
    await pump(
      tester,
      OldTopThreeWidget(usersEntity: _podium, imageRank: '', isPhoto: true, plate: RankingColors.oldBackgrounds[0], isWealth: true, isNeedSmallIcon: false),
    );
    expect(figures(), findsNWidgets(3));
    expect(markOf(b), findsNothing);
    await letGo(tester);
  });

  group('on the real screens, from the callers that hand the podium nothing', () {
    late RankingServerAdapter server;

    setUp(() async {
      server = RankingServerAdapter();
      await di.reset();
      di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
      Places.clear();
      RankingModule().registerDependencies(di);
    });

    tearDown(() async {
      await di.reset();
      Places.clear();
    });

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    // The server's own board (ranking_server_fake.dart): the first place has no figure, the second and the third each have the step to
    // pass ("1.2K"); on the wealth board, which is the second tab.
    final wealth = _boards.first;

    testWidgets('OldRankScreen, wealth board: the second and the third place write their step with the wealth mark', (tester) async {
      await pump(tester, const OldRankScreen(initialIndex: 1), screen: true);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Layan'), findsWidgets);
      final podium = find.byType(OldTopThreeWidget);
      expect(podium, findsOneWidget);
      expect(find.descendant(of: podium, matching: find.text('1,200')), findsNWidgets(2), reason: 'a step on Dana and on Rami');
      expect(find.descendant(of: podium, matching: markOf(wealth)), findsNWidgets(2), reason: 'each with the mark of the wealth board');
      await letGo(tester);
    });
  });
}
