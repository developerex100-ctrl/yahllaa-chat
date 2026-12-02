import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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

const _pictureKey = ValueKey('level_card_picture');

const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);

/// The pale gold of the wallet's coin where it lies under the label of a card, and the blue of its diamond: the colours of the pictures the card
/// really draws (the gold, taken from a shot, is the one that took the white ink on a red card from 4.83:1 to 4.43:1).
const _coinGold = Color(0xFFFADA58);
const _diamondBlue = Color(0xFF5BC8F5);

typedef _Card = ({String type, String titleKey, String title, Color picture});

/// The cards that draw a picture: wealth, charm and charge, and a wealth card with a title long enough to run under the picture.
const _pictureCards = <_Card>[
  (type: 'sender', titleKey: LevelsStrings.wealthCardTitle, title: 'Wealth level 12', picture: _coinGold),
  (type: 'reciever', titleKey: LevelsStrings.charmCardTitle, title: 'Charm level 12', picture: _diamondBlue),
  (type: 'charge', titleKey: 'Charge level {level}', title: 'Charge level 12', picture: _coinGold),
  (
    type: 'sender',
    titleKey: 'The wealth level of someone who has been sending gifts {level}',
    title: 'The wealth level of someone who has been sending gifts 12',
    picture: _coinGold,
  ),
];

/// The three identities the panel's six colours were drawn for, in both looks: the accent and the ink the panel computes on it
/// (`E:/New projects/_ops/qa/panel-colors/six/`).
const _identities = <(String, String, String, String, String)>[
  ('default', '#047857', '#FFFFFF', '#06A779', '#0B1221'),
  ('red', '#DC2626', '#FFFFFF', '#E76C6C', '#0B1221'),
  ('yellow_cream', '#FFD400', '#0B1020', '#FFD400', '#1A1811'),
];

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

/// Every ladder in the middle of its way, level 12 to 13: the texts are "Wealth level 12" (or the title of the card), "Level 12" and "Level 13".
AllLevelsState _state() => const AllLevelsState(
      levelsBadgesRequest: RequestState.loaded,
      levelsBadges: BadgesEntity(
        sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
        reciver: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: '')],
      ),
      userLevelsRequest: RequestState.loaded,
      userLevels: UserLevelsEntity(
        level: LevelEntity(
          senderNum: 5200,
          senderLevel: 12,
          nextSenderLevel: 13,
          senderPer: 60,
          remSenderLevel: 3100,
          reciverNum: 2400,
          reciverLevel: 12,
          nextReciverLevel: 13,
          reciverPer: 60,
          remReceiverLevel: 1800,
        ),
        chargeLevel: ChargeLevelEntity(currentLevel: 12, nextLevel: 13, currentExp: 52000, remaining: 31000, progress: 0.6, expCharge: 1),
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

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// The accent of the hue [hue] and the saturation [saturation] whose luminance (the one the contrast ratio is made of) is [luminance].
Color _accentWithLuminance(double hue, double saturation, double luminance) {
  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 24; i++) {
    final mid = (low + high) / 2;
    if (HSLColor.fromAHSL(1, hue, saturation, mid).toColor().computeLuminance() < luminance) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return HSLColor.fromAHSL(1, hue, saturation, (low + high) / 2).toColor();
}

/// Where the black and the white ink are both close to 4.5:1 on the card (luminance 0.12 to 0.23), twelve hues and a grey at each of four steps.
final _midTones = <Color>[
  for (final luminance in [0.12, 0.16, 0.19, 0.23]) ...[
    for (var hue = 0; hue < 360; hue += 30) _accentWithLuminance(hue.toDouble(), 0.8, luminance),
    _accentWithLuminance(0, 0, luminance),
  ],
];

typedef _Shot = ({int width, ByteData data});

Color _at(_Shot shot, int x, int y) {
  final i = (y * shot.width + x) * 4;
  return Color.fromARGB(255, shot.data.getUint8(i), shot.data.getUint8(i + 1), shot.data.getUint8(i + 2));
}

/// The largest difference of one channel between two colours, in the 255 steps a pixel holds.
int _steps(Color a, Color b) {
  int channel(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  return [16, 8, 0].map((s) => (channel(a, s) - channel(b, s)).abs()).reduce(math.max);
}

/// The pixels the screen drew, the top 480 rows (the card, long title and all, is on them): the screen is 375x812 at a pixel ratio of 1, so a
/// pixel is a logical pixel.
Future<_Shot> _paint(WidgetTester t) async {
  late _Shot shot;
  await t.runAsync(() async {
    final view = t.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final img = await layer.toImage(const Rect.fromLTWH(0, 0, 375, 480), pixelRatio: 1);
    final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    shot = (width: img.width, data: data);
    img.dispose();
  });
  return shot;
}

/// Takes the ink out of every text of the card and keeps the layout: what the screen draws after it is what lies BEHIND the texts.
void _hideTexts(WidgetTester t) {
  final inCard = find.descendant(of: find.byKey(const ValueKey('level_card')), matching: find.byType(RichText));
  for (final paragraph in t.renderObjectList<RenderParagraph>(inCard)) {
    final span = paragraph.text as TextSpan;
    paragraph.text = TextSpan(text: span.text, children: span.children, style: span.style?.copyWith(color: const Color(0x00000000)));
  }
}

/// The least contrast [ink] has with a pixel inside [box].
double _worstBehind(_Shot shot, Rect box, Color ink) {
  var worst = double.infinity;
  final seen = <int>{};
  final height = shot.data.lengthInBytes ~/ (shot.width * 4);
  for (var y = box.top.ceil(); y < math.min(box.bottom.floor(), height); y++) {
    for (var x = box.left.ceil(); x < math.min(box.right.floor(), shot.width); x++) {
      final pixel = _at(shot, x, y);
      if (seen.add(pixel.toARGB32())) worst = math.min(worst, ColorManager.contrastRatio(ink, pixel));
    }
  }
  return worst;
}

/// What the card painted behind its texts: the accent, the ink, the least contrast the ink has behind a text and which text it is, the contrast
/// the ink has on the card alone, the pixel under the first text that the picture reaches and whether that pixel is not the card's.
typedef _Behind = ({Color accent, Color ink, double worst, String worstText, double flat, Color under, bool seen});

String _why(String what, _Behind r) =>
    '$what: card ${_hex(r.accent)} ink ${_hex(r.ink)}, ${r.worstText} ${r.worst.toStringAsFixed(2)}:1 (the card alone ${r.flat.toStringAsFixed(2)}:1)';

/// What the card of a level draws BEHIND its texts, read from the pixels the card paints (not from a formula): the least contrast the ink of the
/// card has with anything painted behind the title and the two level labels. 4.5:1 is the least for small text.
/// The faint coin or diamond of the wallet lies under those texts, and a picture is any colour a wallet (or a buyer) puts in the place: the card
/// is tried with a white one, a black one and the colour of the picture of its own ladder, on the identities of the panel's six colours and on a
/// sweep of accents that sit where black and white ink are both close to 4.5:1 (that is where a picture laid over the card in its own colours
/// takes the ink under it).
/// The texts are taken out of the drawing before it is read (the layout stays), so what is read is what is behind them and not their own pixels.
void main() {
  late _FakeLevelBloc bloc;

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('level_card_picture').path));
  setUp(() {
    bloc = _FakeLevelBloc()..show(_state());
    GetIt.instance.registerSingleton<LevelBloc>(bloc);
  });
  tearDown(() async {
    Places.clearPlace('wallet.coin_icon');
    AppThemeMode.setForTest(null);
    await GetIt.instance.reset();
  });

  /// A phone screen for the test. The test font draws every letter as a full square, so a text that fits on a phone overflows here: the
  /// colours are what these tests read, not the layout (the same filter `level_card_matches_the_app_test.dart` uses).
  void screen(WidgetTester t) {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    addTearDown(t.view.reset);
  }

  /// Draws the card [card] with a picture of the colour [picture] in the place of the wallet's coin, and reads what is painted behind its texts.
  Future<_Behind> behind(
    WidgetTester t,
    _Card card,
    Color picture, {
    TextDirection dir = TextDirection.ltr,
    ThemeChoice look = ThemeChoice.light,
  }) async {
    AppThemeMode.setForTest(look);
    Places.clearPlace('wallet.coin_icon');
    Places.register(
      'wallet.coin_icon',
      PlaceEntry(id: 'test', data: {
        'build': (Map<String, Object?> args) {
          final side = (args['width'] as num).toDouble();
          return Container(key: _pictureKey, width: side, height: side, color: picture);
        },
      }),
    );
    await t.pumpWidget(ScreenUtilInit(
      key: UniqueKey(),
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: look == ThemeChoice.dark ? ThemeData.dark() : ThemeData.light(),
        builder: (c, w) => Directionality(textDirection: dir, child: w!),
        home: Scaffold(body: SingleChildScrollView(child: LevelCard(type: card.type, titleKey: card.titleKey))),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));

    final accent = AppRole.accent;
    final ink = LevelCard.inkFor(accent, AppRole.onAccent);
    final boxes = <(String, Rect)>[
      ('the next level', t.getRect(find.text('Level 13'))),
      ('the title', t.getRect(find.text(card.title))),
      ('the current level', t.getRect(find.text('Level 12'))),
    ];
    final mark = t.getRect(find.byKey(_pictureKey));
    _hideTexts(t);
    await t.pump();
    final shot = await _paint(t);

    var worst = double.infinity;
    var worstText = '';
    for (final (name, box) in boxes) {
      final w = _worstBehind(shot, box, ink);
      if (w < worst) {
        worst = w;
        worstText = name;
      }
    }
    // a pixel under the first text the picture reaches: it must be the card with the picture on it, not the bare card
    var under = accent;
    for (final (_, box) in boxes) {
      final overlap = box.intersect(mark);
      if (overlap.width > 0 && overlap.height > 0) {
        under = _at(shot, overlap.center.dx.floor(), overlap.center.dy.floor());
        break;
      }
    }
    return (
      accent: accent,
      ink: ink,
      worst: worst,
      worstText: worstText,
      flat: ColorManager.contrastRatio(ink, accent),
      under: under,
      seen: _steps(under, accent) >= 2,
    );
  }

  /// What is wrong with what the card painted behind its texts, or null: the ink reads 4.5:1 on all of it and never worse than on the card alone.
  /// The picture must also show on a card that is not black or white (a measure that cannot see the picture proves nothing).
  String? wrong(String what, _Behind r) {
    final luminance = r.accent.computeLuminance();
    if (!r.worst.isFinite) return _why('$what: nothing was measured', r);
    if (r.worst < 4.5) return _why('$what reads under 4.5', r);
    if (r.worst < r.flat - 0.05) return _why('$what reads worse than on the card alone', r);
    if (luminance > 0.03 && luminance < 0.75 && !r.seen) return _why('$what: the picture is not drawn behind the texts', r);
    return null;
  }

  for (final (name, lightPrimary, lightOn, darkPrimary, darkOn) in _identities) {
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('$name, $look: the texts of every card read 4.5:1 on what is painted behind them, whatever colour the picture is', (t) async {
        screen(t);
        _install(lightPrimary: lightPrimary, lightOn: lightOn, darkPrimary: darkPrimary, darkOn: darkOn);
        final bad = <String>[];
        for (final card in _pictureCards) {
          for (final picture in [_white, _black, card.picture]) {
            final problem = wrong('${card.type} "${card.title}" with a ${_hex(picture)} picture', await behind(t, card, picture, look: look));
            if (problem != null) bad.add(problem);
          }
        }
        expect(bad, isEmpty, reason: bad.take(6).join('\n'));
      });

      testWidgets('$name, $look: the same from right to left', (t) async {
        screen(t);
        _install(lightPrimary: lightPrimary, lightOn: lightOn, darkPrimary: darkPrimary, darkOn: darkOn);
        final bad = <String>[];
        for (final picture in [_white, _black, _coinGold]) {
          final problem = wrong('right to left, a ${_hex(picture)} picture', await behind(t, _pictureCards.first, picture, dir: TextDirection.rtl, look: look));
          if (problem != null) bad.add(problem);
        }
        expect(bad, isEmpty, reason: bad.take(6).join('\n'));
      });
    }
  }

  testWidgets('${_midTones.length} accents where black and white ink are both close to 4.5:1: the texts read 4.5:1 behind a white and a black picture', (t) async {
    screen(t);
    final bad = <String>[];
    for (final accent in _midTones) {
      _install(lightPrimary: _hex(accent), darkPrimary: _hex(accent));
      for (final picture in [_white, _black]) {
        final problem = wrong('wealth card with a ${_hex(picture)} picture', await behind(t, _pictureCards.first, picture));
        if (problem != null) bad.add(problem);
      }
    }
    expect(bad, isEmpty, reason: '${bad.length} of ${_midTones.length * 2}:\n${bad.take(6).join('\n')}');
  });

  testWidgets('the picture is the card in a shade, not its own colours: the same pixel under it whatever colour it is, the card moved a tenth away from the ink', (t) async {
    screen(t);
    _install(lightPrimary: '#DC2626', lightOn: '#FFFFFF', darkPrimary: '#E76C6C', darkOn: '#0B1221');
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      final pixels = <Color>[];
      late _Behind first;
      for (final picture in [_white, _black, _coinGold, _diamondBlue]) {
        final r = await behind(t, _pictureCards.first, picture, look: look);
        first = r;
        pixels.add(r.under);
      }
      final away = first.ink.computeLuminance() > first.accent.computeLuminance() ? ColorMath.black : ColorMath.white;
      final shade = Color.alphaBlend(away.withValues(alpha: 0.1), first.accent);
      for (final pixel in pixels) {
        expect(_steps(pixel, shade), lessThanOrEqualTo(1), reason: '$look: ${_hex(pixel)} under the picture, the card a tenth away from the ink is ${_hex(shade)}');
      }
      expect(_steps(shade, first.accent), greaterThanOrEqualTo(2), reason: '$look: the picture is seen');
    }
  });

  // The measure above only means something if the picture the old way (its own colours, see-through, over the card) fails it. It does, on about
  // half of these accents: the ink of a mid-tone card is 4.6:1 to 5.5:1 and a tenth of a picture of the colour of the ink's side takes it under.
  test('a picture laid over the card in its own colours takes the ink under 4.5:1 on many of the accents (what the measure is there to catch)', () {
    var failures = 0;
    for (final accent in _midTones) {
      final ink = LevelCard.inkFor(accent, _white);
      final toward = ink.computeLuminance() > accent.computeLuminance() ? _white : _black;
      if (ColorManager.contrastRatio(ink, Color.alphaBlend(toward.withValues(alpha: 0.1), accent)) < 4.5) failures++;
    }
    expect(failures, greaterThan(_midTones.length ~/ 4), reason: 'the sweep must hold the shape that failed, or it proves nothing');
    // and the one that was seen: the pale gold of the coin over the red accent of the light look
    final red = Color.alphaBlend(_coinGold.withValues(alpha: 0.1), const Color(0xFFDC2626));
    expect(ColorManager.contrastRatio(_white, red), lessThan(4.5));
  });
}
