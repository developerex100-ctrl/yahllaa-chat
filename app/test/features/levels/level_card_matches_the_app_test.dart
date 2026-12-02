import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_state.dart';
import 'package:general/src/features/levels/domain/charge_level_entity.dart';
import 'package:general/src/features/levels/domain/level_badges_entity.dart';
import 'package:general/src/features/levels/domain/level_entity.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_entity.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/levels_strings.dart';
import 'package:general/src/features/levels/view/level_page.dart';

import '../../support/panel_colors_fixture.dart';

class _NoBadges implements LevelsBadgesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoUser implements UserLevelsUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}


/// A bloc that keeps the state it is given and ignores the events the page sends (no network).
class _FakeLevelBloc extends LevelBloc {
  _FakeLevelBloc() : super(levelsBadgesUc: _NoBadges(), userLevelUc: _NoUser());

  void show(AllLevelsState s) => emit(s);

  @override
  void add(LevelsEvent event) {}
}

AllLevelsState _state({double senderPer = 0, int senderLevel = 0, int senderNum = 0, int remaining = 500}) => AllLevelsState(
      levelsBadgesRequest: RequestState.loaded,
      levelsBadges: const BadgesEntity(
        sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
        reciver: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
      ),
      userLevelsRequest: RequestState.loaded,
      userLevels: UserLevelsEntity(
        level: LevelEntity(
          senderNum: senderNum,
          senderLevel: senderLevel,
          nextSenderLevel: senderLevel + 1,
          senderPer: senderPer,
          remSenderLevel: remaining,
          reciverNum: 0,
          reciverLevel: 0,
          nextReciverLevel: 1,
          reciverPer: 0,
          remReceiverLevel: 500,
        ),
      ),
    );

/// Where a user stands on one ladder: his level (the next is one more), how far to the next in percent, the experience he has and what is left.
typedef _Rung = ({int level, int percent, int exp, int remaining});

/// The answer with each of the three ladders at the place it is given: what `levels/user` says for wealth and charm (`level`), the charge level
AllLevelsState _ladders({required _Rung wealth, required _Rung charm, required _Rung charge}) => AllLevelsState(
      levelsBadgesRequest: RequestState.loaded,
      levelsBadges: const BadgesEntity(
        sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
        reciver: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
      ),
      userLevelsRequest: RequestState.loaded,
      userLevels: UserLevelsEntity(
        level: LevelEntity(
          senderNum: wealth.exp,
          senderLevel: wealth.level,
          nextSenderLevel: wealth.level + 1,
          senderPer: wealth.percent.toDouble(),
          remSenderLevel: wealth.remaining,
          reciverNum: charm.exp,
          reciverLevel: charm.level,
          nextReciverLevel: charm.level + 1,
          reciverPer: charm.percent.toDouble(),
          remReceiverLevel: charm.remaining,
        ),
        chargeLevel: ChargeLevelEntity(
          currentLevel: charge.level,
          nextLevel: charge.level + 1,
          currentExp: charge.exp,
          remaining: charge.remaining,
          progress: charge.percent / 100,
          expCharge: 1,
        ),
      ),
    );

/// Puts a panel in force: the test fixture, with the accent (`primary`) and the ink on it (`on_primary`) of each look replaced when given.
void _install({String? lightPrimary, String? lightOn, String? darkPrimary, String? darkOn}) {
  final bundled = panelColorsFixture();
  final json = jsonDecode(jsonEncode(bundled)) as Map<String, dynamic>;
  void put(String look, String role, String? hex) {
    if (hex != null) (json[look] as Map<String, dynamic>)[role] = hex;
  }

  put('light', 'primary', lightPrimary);
  put('light', 'on_primary', lightOn);
  put('dark', 'primary', darkPrimary);
  put('dark', 'on_primary', darkOn);
  PanelColors.install(json);
  ConstantsManager.colorsNotifier.value++;
}

/// One accent in both looks, the way the panel's six colours turn out for it: the accent and the ink the panel computes on it.
void _installPrimary(String? primaryHex, {String? onPrimaryHex}) => _install(
      lightPrimary: primaryHex,
      lightOn: onPrimaryHex,
      darkPrimary: primaryHex,
      darkOn: onPrimaryHex,
    );

Future<void> _open(WidgetTester t, Widget home, {TextDirection dir = TextDirection.ltr, ThemeChoice look = ThemeChoice.light, double textScale = 1}) async {
  // The test font draws every letter as a full square, so a text that fits on a phone overflows here: the colours and
  // the numbers are what these tests check, not the layout (the same filter `levels_charge/level_page_tabs_test.dart` uses).
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exceptionAsString().contains('overflowed')) return;
    prev?.call(d);
  };
  addTearDown(() => FlutterError.onError = prev);
  AppThemeMode.setForTest(look);
  addTearDown(() => AppThemeMode.setForTest(null));
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(375, 812);
  addTearDown(t.view.reset);
  await t.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: look == ThemeChoice.dark ? ThemeData.dark() : ThemeData.light(),
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: dir, child: w!),
      ),
      home: home,
    ),
  ));
  await t.pump(const Duration(milliseconds: 300));
}

Future<Color> _pixel(WidgetTester t, Offset at) async {
  late Color out;
  await t.runAsync(() async {
    final view = t.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final img = await layer.toImage(view.paintBounds, pixelRatio: 1);
    final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final i = (at.dy.round() * img.width + at.dx.round()) * 4;
    out = Color.fromARGB(data.getUint8(i + 3), data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  });
  return out;
}

/// A colour the screen drew: the one asked for, to the 8 bits a pixel holds (the maths of a blend keeps its fractions, a pixel does not).
Matcher _within1of255(Color want) => predicate<Color>(
      (got) => (got.r - want.r).abs() <= 1 / 255 + 1e-9 && (got.g - want.g).abs() <= 1 / 255 + 1e-9 && (got.b - want.b).abs() <= 1 / 255 + 1e-9,
      'is within one step of 255 of $want',
    );

/// The three identities the panel's six colours were drawn for, in both looks: the accent and the ink the panel computes on it
/// (`E:/New projects/_ops/qa/panel-colors/six/`). The red one in the light look is the one a panel laid with the ink itself failed (4.3:1).
const _identities = <(String, String, String, String, String)>[
  ('default', '#047857', '#FFFFFF', '#06A779', '#0B1221'),
  ('red', '#DC2626', '#FFFFFF', '#E76C6C', '#0B1221'),
  ('yellow_cream', '#FFD400', '#0B1020', '#FFD400', '#1A1811'),
];

void main() {
  late _FakeLevelBloc bloc;

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('level_card_matches').path));
  setUp(() {
    bloc = _FakeLevelBloc();
    GetIt.instance.registerSingleton<LevelBloc>(bloc);
  });
  tearDown(() async {
    Places.clearPlace('wallet.coin_icon');
    await GetIt.instance.reset();
  });

  Future<void> card(WidgetTester t, {ThemeChoice look = ThemeChoice.light, TextDirection dir = TextDirection.ltr, double textScale = 1, String titleKey = LevelsStrings.wealthCardTitle}) =>
      _open(t, Scaffold(body: SingleChildScrollView(child: LevelCard(type: 'sender', titleKey: titleKey))), look: look, dir: dir, textScale: textScale);

  Rect barRect(WidgetTester t) => t.getRect(find.byKey(const ValueKey('level_card_bar')));

  double barValue(WidgetTester t) =>
      t.widget<LinearProgressIndicator>(find.descendant(of: find.byKey(const ValueKey('level_card_bar')), matching: find.byType(LinearProgressIndicator))).value!;

  /// Hands the page a new state while it is open. The bloc passes the state on in a microtask, so the first pump takes it in
  /// and only the second one draws it.
  Future<void> show(WidgetTester t, AllLevelsState s) async {
    bloc.show(s);
    await t.pump();
    await t.pump();
  }

  /// The ink of the card as the widget works it out, the accent and the panel under the two figures.
  ({Color card, Color ink, Color panel}) colours() {
    final accent = AppRole.accent;
    final ink = LevelCard.inkFor(accent, AppRole.onAccent);
    return (card: accent, ink: ink, panel: LevelCard.panelFor(accent, ink));
  }

  for (final look in ThemeChoice.values.where((l) => l != ThemeChoice.system)) {
    testWidgets('the bar at 0% is empty and at 60% is filled, $look: the pixels differ and the fill is the ink of the card', (t) async {
      bloc.show(_state(senderPer: 0));
      await card(t, look: look);
      final ink = colours().ink;
      // 30% along the bar from its start: inside the fill of a 60% bar, inside the empty track of a 0% bar
      final r = barRect(t);
      final probe = Offset(r.left + r.width * 0.3, r.center.dy);
      final empty = await _pixel(t, probe);

      await show(t, _state(senderPer: 60));
      final filled = await _pixel(t, probe);

      expect(empty, isNot(equals(filled)), reason: '0% must not look like 60%');
      expect(filled, ink, reason: 'the fill is the ink of the card');
      expect(empty, isNot(equals(ink)), reason: 'the empty track is not the fill');
      final track = Color.alphaBlend(ink.withValues(alpha: LevelCard.trackAlpha), AppRole.accent);
      expect((empty.r - track.r).abs() + (empty.g - track.g).abs() + (empty.b - track.b).abs(), lessThan(0.06), reason: 'the track is the ink, see-through, on the card');
    });
  }

  testWidgets('the bar widget carries the fraction, the ink as fill and the see-through ink as track', (t) async {
    bloc.show(_state(senderPer: 0));
    await card(t);
    LinearProgressIndicator bar() => t.widget<LinearProgressIndicator>(find.descendant(of: find.byKey(const ValueKey('level_card_bar')), matching: find.byType(LinearProgressIndicator)));
    expect(bar().value, 0);
    await show(t, _state(senderPer: 60));
    expect(bar().value, closeTo(0.6, 1e-9));
    final ink = colours().ink;
    expect(bar().color, ink);
    expect(bar().backgroundColor, ink.withValues(alpha: LevelCard.trackAlpha));
    expect(bar().backgroundColor, isNot(equals(AppRole.border)), reason: 'not the pale border the kit gives a bar by default');
  });

  // The ink of a card is the ink the buttons wear on the accent (`on_primary`, what the panel computes for it) while that reads on the card;
  // a panel whose `on_primary` does not read on its own accent (the bundled white on a yellow accent) gets the black or white that does.
  for (final primary in [
    ('a dark accent', '#0B3D91', null, 0xFFFFFFFF),
    ('a light accent the buttons ink does not read on', '#FFD400', null, 0xFF000000),
    ('a light accent with the dark ink the panel computes for it', '#FFD400', '#0B1020', 0xFF0B1020),
    ('the default accent', null, null, null),
  ]) {
    testWidgets('the card is the accent and every ink on it reads on it: ${primary.$1}', (t) async {
      _installPrimary(primary.$2, onPrimaryHex: primary.$3);
      bloc.show(_state(senderPer: 30));
      await card(t);
      final accent = AppRole.accent;
      final ink = colours().ink;
      if (primary.$4 != null) expect(ink.toARGB32(), primary.$4, reason: 'the buttons ink when it reads, else white on a dark accent and black on a light one');
      if (primary.$4 == null || primary.$3 != null) expect(ink, AppRole.onAccent, reason: 'the same ink the buttons wear on the accent');

      final decorated = t.widgetList<Container>(find.byType(Container)).where((c) => c.decoration is BoxDecoration && (c.decoration as BoxDecoration).color == accent);
      expect(decorated, isNotEmpty, reason: 'the card is painted with AppRole.accent');
      for (final text in ['Wealth level 0', 'Level 0', 'Level 1', LevelsStrings.currentExperienceLevel, LevelsStrings.nextlevel]) {
        expect(t.widget<Text>(find.text(text)).style?.color, ink, reason: '"$text" is in the ink of the card');
      }
      expect(ColorManager.contrastRatio(ink, accent), greaterThanOrEqualTo(4.5));
    });
  }

  testWidgets('the numbers are in their text: "Wealth level 0", "Level 0", "Level 1" with a space, never "Level0"', (t) async {
    bloc.show(_state(senderLevel: 0));
    await card(t);
    expect(find.text('Wealth level 0'), findsOneWidget);
    expect(find.text('Level 0'), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    expect(LevelsStrings.levelLabel, contains('{level}'));
    expect(LevelsStrings.wealthCardTitle, contains('{level}'));
    expect(LevelsStrings.charmCardTitle, contains('{level}'));
  });

  testWidgets('a user at level 1 reads "Wealth level 1" on the card and "Level 1" and "Level 2" at the two ends of the bar', (t) async {
    bloc.show(_state(senderLevel: 1, senderPer: 40, senderNum: 538, remaining: 57));
    await card(t);
    expect(find.text('Wealth level 1'), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('Level 2'), findsOneWidget);
    expect(find.text('538'), findsOneWidget);
    expect(find.text('57'), findsOneWidget);
  });

  // The three cards, one card widget, each reading its own ladder. Every ladder is at a place of its own (nothing is the same on two of them), so a
  // card that reads another ladder's field, or takes a percent for a fraction (the charge answer is a fraction, the other two a percent), shows a
  // number that is not its own.
  final ladders = <({String type, String titleKey, String name})>[
    (type: 'sender', titleKey: LevelsStrings.wealthCardTitle, name: 'Wealth level'),
    (type: 'reciever', titleKey: LevelsStrings.charmCardTitle, name: 'Charm level'),
    (type: 'charge', titleKey: 'Charge level {level}', name: 'Charge level'),
  ];
  const places = <String, _Rung>{
    'sender': (level: 3, percent: 30, exp: 3003, remaining: 301),
    'reciever': (level: 5, percent: 40, exp: 5005, remaining: 502),
    'charge': (level: 7, percent: 60, exp: 7007, remaining: 703),
  };
  AllLevelsState ladderState(Map<String, _Rung> at) => _ladders(wealth: at['sender']!, charm: at['reciever']!, charge: at['charge']!);

  for (final l in ladders) {
    testWidgets('the ${l.name} card reads its own ladder: its two levels, the bar, the two figures, and nothing of the other two', (t) async {
      bloc.show(ladderState(places));
      await _open(t, Scaffold(body: SingleChildScrollView(child: LevelCard(type: l.type, titleKey: l.titleKey))));
      final mine = places[l.type]!;
      expect(find.text('${l.name} ${mine.level}'), findsOneWidget);
      expect(find.text('Level ${mine.level}'), findsOneWidget);
      expect(find.text('Level ${mine.level + 1}'), findsOneWidget);
      expect(find.text('${mine.exp}'), findsOneWidget);
      expect(find.text('${mine.remaining}'), findsOneWidget);
      expect(barValue(t), closeTo(mine.percent / 100, 1e-9), reason: 'the bar is ${mine.percent}% of the way, 0.${mine.percent} (the charge answer sends the fraction itself)');
      for (final other in places.entries.where((e) => e.key != l.type)) {
        expect(find.text('${other.value.exp}'), findsNothing, reason: 'the ${other.key} experience is not on this card');
        expect(find.text('${other.value.remaining}'), findsNothing, reason: 'nor what is left on the ${other.key} ladder');
        expect(find.text('Level ${other.value.level}'), findsNothing, reason: 'nor its level');
      }
    });

    testWidgets('the ${l.name} card starts from zero: level 0 then level 1, an empty bar, 0 experience, while the other two ladders are far on', (t) async {
      final zero = (level: 0, percent: 0, exp: 0, remaining: places[l.type]!.remaining);
      bloc.show(ladderState({...places, l.type: zero}));
      await _open(t, Scaffold(body: SingleChildScrollView(child: LevelCard(type: l.type, titleKey: l.titleKey))));
      expect(find.text('${l.name} 0'), findsOneWidget);
      expect(find.text('Level 0'), findsOneWidget);
      expect(find.text('Level 1'), findsOneWidget);
      expect(barValue(t), 0);
      expect(find.text('0'), findsOneWidget, reason: 'zero experience');
      expect(find.text('${zero.remaining}'), findsOneWidget);
    });
  }

  // The two figures sit on a panel. Read from the PIXELS the card draws (not from the formula): the ink on the card and the ink on the panel
  // are both 4.5:1 or more, in every look of every identity. The panel used to be the ink laid over the card, which pulled it toward the ink
  // and left a red accent's figures at 4.3:1.
  for (final (name, lightPrimary, lightOn, darkPrimary, darkOn) in _identities) {
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('the figures read on their panel from the pixels: $name, $look', (t) async {
        _install(lightPrimary: lightPrimary, lightOn: lightOn, darkPrimary: darkPrimary, darkOn: darkOn);
        bloc.show(_state(senderPer: 30));
        await card(t, look: look);
        final c = colours();

        final cardRect = t.getRect(find.byKey(const ValueKey('level_card')));
        final panelRect = t.getRect(find.byKey(const ValueKey('level_card_panel')));
        // a blank spot of each: the card under the panel (the least height leaves room there), the corner of the panel inside its padding
        final onCard = await _pixel(t, Offset(cardRect.left + 12, cardRect.bottom - 4));
        final onPanel = await _pixel(t, Offset(panelRect.left + 8, panelRect.top + 8));
        // inside a letter of the figure: the test font draws a letter as a full square of the ink
        final figure = t.getRect(find.text('500').first);
        final inked = await _pixel(t, figure.center);

        expect(onCard, c.card, reason: 'the card is the accent');
        expect(onPanel, _within1of255(c.panel), reason: 'the panel is the card moved away from the ink');
        expect(inked, c.ink, reason: 'the figure is in the ink');
        expect(ColorManager.contrastRatio(inked, onCard), greaterThanOrEqualTo(4.5), reason: 'the ink on the card');
        expect(ColorManager.contrastRatio(inked, onPanel), greaterThanOrEqualTo(4.5), reason: 'the ink on the panel');
        expect(ColorManager.contrastRatio(inked, onPanel), greaterThanOrEqualTo(ColorManager.contrastRatio(inked, onCard)), reason: 'the panel never reads worse than the card');
        expect(onPanel, isNot(equals(onCard)), reason: 'the panel is seen on the card');
      });
    }
  }

  // Nothing in the card has a fixed height: a long title at twice the system font grows the card, and every text stays inside it.
  testWidgets('the card grows with its text: a long title at twice the system font is not cut', (t) async {
    const long = 'The wealth level of someone who has been sending gifts for a very long time {level}';
    bloc.show(_state(senderPer: 30, senderNum: 123456789, remaining: 987654321));

    Future<({Rect card, Rect panel, List<Rect> texts})> measure(double scale) async {
      await card(t, textScale: scale, titleKey: long);
      final texts = <Rect>[
        t.getRect(find.textContaining('The wealth level of someone')),
        t.getRect(find.text('Level 0')),
        t.getRect(find.text('Level 1')),
        t.getRect(find.text('123456789')),
        t.getRect(find.text('987654321')),
        t.getRect(find.text(LevelsStrings.currentExperienceLevel)),
        t.getRect(find.text(LevelsStrings.nextlevel)),
      ];
      return (card: t.getRect(find.byKey(const ValueKey('level_card'))), panel: t.getRect(find.byKey(const ValueKey('level_card_panel'))), texts: texts);
    }

    final normal = await measure(1);
    final big = await measure(2);
    expect(big.card.height, greaterThan(normal.card.height), reason: 'the card is as tall as its text needs, not a fixed height');
    expect(big.panel.height, greaterThan(normal.panel.height), reason: 'and so is the panel of the figures');
    for (final shot in [normal, big]) {
      expect(shot.panel.bottom, lessThanOrEqualTo(shot.card.bottom + 0.01), reason: 'the panel is inside the card');
      for (final r in shot.texts) {
        expect(r.bottom, lessThanOrEqualTo(shot.card.bottom + 0.01), reason: 'a text ends below the card: $r in ${shot.card}');
        expect(r.top, greaterThanOrEqualTo(shot.card.top - 0.01));
      }
    }
  });

  testWidgets('the card is as wide as the page leaves it, on both screen widths, not a width of its own', (t) async {
    bloc.show(_state());
    await card(t);
    final wide = t.getRect(find.byKey(const ValueKey('level_card')));
    expect(wide.width, 375 - 2 * 25, reason: 'the page width less the 25 margin of each side');
    t.view.physicalSize = const Size(320, 812);
    await t.pump();
    expect(t.getRect(find.byKey(const ValueKey('level_card'))).width, 320 - 2 * 25);
  });

  // The coin (wealth, charge) or the diamond (charm) a wallet puts in the `wallet.coin_icon` place is a faint picture inside the card, under
  // every text; before it was laid over the card, on top of the avatar and the title.
  group('the faint picture of the card', () {
    const markKey = ValueKey('the_mark');
    const markColour = Color(0xFFFF00FF);

    void fillPlace() => Places.register(
          'wallet.coin_icon',
          PlaceEntry(id: 'test', data: {
            'build': (Map<String, Object?> args) =>
                Container(key: markKey, width: (args['width'] as num).toDouble(), height: (args['width'] as num).toDouble(), color: markColour),
          }),
        );

    for (final dir in TextDirection.values) {
      testWidgets('it is inside the card, on the side the avatar is not on, and under the texts: $dir', (t) async {
        fillPlace();
        bloc.show(_state());
        await card(t, dir: dir);
        final cardRect = t.getRect(find.byKey(const ValueKey('level_card')));
        final mark = t.getRect(find.byKey(markKey));
        expect(mark.top, greaterThanOrEqualTo(cardRect.top), reason: 'not above the card');
        expect(mark.left, greaterThanOrEqualTo(cardRect.left));
        expect(mark.right, lessThanOrEqualTo(cardRect.right));
        final avatar = t.getRect(find.byType(UserImage));
        expect((mark.center.dx - cardRect.center.dx).sign, isNot((avatar.center.dx - cardRect.center.dx).sign), reason: 'the avatar and the picture are on opposite sides');

        // the label at the far end of the bar is under the picture: its pixel is the ink itself (the test font draws a letter as a full square),
        // not the ink with the picture over it
        final label = t.getRect(find.text('Level 1'));
        expect(label.overlaps(mark), isTrue, reason: 'the picture reaches the label, so this checks the order they are drawn in');
        final at = Offset(label.left + label.width * 0.5, label.center.dy);
        expect(await _pixel(t, at), colours().ink, reason: 'the picture is over the text');
      });
    }

    testWidgets('the charm card draws it too', (t) async {
      fillPlace();
      bloc.show(_state());
      await _open(t, const Scaffold(body: SingleChildScrollView(child: LevelCard(type: 'reciever', titleKey: LevelsStrings.charmCardTitle))));
      expect(find.byKey(markKey), findsOneWidget);
    });
  });

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('the level page follows the $look look of the app, it is not dark in both', (t) async {
      bloc.show(_state());
      await _open(t, const LevelPage(), look: look);
      final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, ColorManager.scaffoldBg);
      final dark = PanelColors.of(Brightness.dark).background;
      if (look == ThemeChoice.light) {
        expect(scaffold.backgroundColor, isNot(equals(dark)), reason: 'the light look gets the light page');
      } else {
        expect(scaffold.backgroundColor, dark);
      }
    });
  }
}
