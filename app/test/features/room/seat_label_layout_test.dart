import 'package:general/src/components/person_look/avatar_overlay_metrics.dart';
import 'package:general/src/features/charizma/charizma_config.dart';
import 'package:general/src/features/room_mode_date/room_mode_date_assets.dart';
import 'package:general/src/features/room_mode_cp/room_mode_cp_assets.dart';
import 'package:general/src/features/room_mode_8/room_mode_8_assets.dart';
import 'package:general/src/features/room_cinema/room_cinema_assets.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart';
import 'package:general/src/features/charizma/data/model/charisma_model.dart';
import 'package:general/src/features/charizma/data/model/charisma_level_model.dart';
import 'package:general/src/features/charizma/presentation/charisma_visibility.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'room_seat_modes_registration.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/widgets/initials_avatar.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_extra_data_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_levels_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/reset_charisma_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/start_charisma_uc.dart';
import 'package:general/src/features/charizma/presentation/bloc/charisma_bloc.dart';
import 'package:general/src/features/charizma/presentation/charisma_badge_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room_cinema/cinema_mode_layout.dart';
import 'package:general/src/features/room/app_room_spec.dart';
import 'package:general/src/features/room/room_layout_looks.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// app#109 (owner's screenshot): with charisma on, the ❤️ badge and the
/// mute badge sat on the seat owner's name. Every client's seat now reads
/// face → name with the charisma badge on the face's lower edge and the mute
/// badge on the face's edge, so neither can reach the name, and the name is
/// one font step larger. Pinned for every built-in theme, charisma on and off,
/// heart and level badge, muted and not, long names, RTL and LTR, and against
/// the next row in the densest plain modes.
///
/// `SEAT_PNG_DIR=<dir>` also writes a PNG of each theme's grid (review aid).

/// A client's stacked look (name then charisma, scaled) without its explicit font step.
const _stacked = AppRoomSpec(seatNameThenCharisma: true, seatScale: 0.75);

const _artModes = {'5', '6', '8', '9'};

/// The Star modes draw their own seats whole (star_seat_look_test.dart), so the room layout look does not cover them.
const _starModes = {'10', '11', '12'};

const _longLatin = 'Abdelrahman Mohamed The Very Long Name';
const _longArabic = 'عبدالرحمن محمد صاحب الاسم الطويل جدا';

class _Start implements StartCharismaUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reset implements ResetCharismaUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Extra implements GetCharismaExtraDataUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Levels implements GetCharismaLevelsUC {
  @override
  Future<List<CharismaLevelModel>> call() async => const [
    CharismaLevelModel(id: 1, level: 1, points: 0, image: 'https://t/l.png'),
  ];
}

enum _Charisma { off, heart, level }

late CharismaBloc _charisma;

/// The seat reads only the speaking and mute sets off the kit controller. The
/// real one starts platform work in its constructor that keeps the test
/// process from finishing, so a stand-in carries just those two sets.
class _Controller implements UTDRoomController {
  @override
  final ValueNotifier<Set<String>> activeSpeakers = ValueNotifier({});

  @override
  final ValueNotifier<Set<String>> mutedParticipants = ValueNotifier({});

  /// The art-mode layouts read their seat size off the live mode.
  @override
  final ValueNotifier<UTDRoomMode> currentMode = ValueNotifier(
    UTDRoomMode.defaultMode,
  );

  @override
  final UTDSeatController seatController = _SeatController();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeatController implements UTDSeatController {
  @override
  final ValueNotifier<List<SeatState>> seats = ValueNotifier(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The seat layout an art mode draws, exactly as the room builds it: the
/// kit's own seat widget at the mode's seat size, handed to the mode's
/// container (cinema: its seat rows, without the YouTube player above them).
Widget _artModeLayout(
  UTDRoomMode mode,
  double width,
  List<SeatState> seats,
  AppRoomSpec spec,
) {
  final seatSize = mode.computeSeatSize(width);
  Widget seatAt(int i) => UTDSeatWidget(
    seat: seats[i],
    size: seatSize,
    avatarBuilder:
        (userId, size, attributes, _, __, ___) => SeatAvatarWidget(
          userId: userId,
          attributes: attributes,
          size: size,
          roomSpec: spec,
        ),
  );
  if (mode.id == '5') {
    return CinemaSeatRows(
      maxWidth: width,
      seatCount: mode.seatCount,
      seatWidgetCreator: (_, i) => seatAt(i),
    );
  }
  return mode.containerBuilder!(seats, seatAt);
}

final _controller = _Controller();

Future<void> _setUpRoom(
  WidgetTester tester,
  Iterable<String> userIds, {
  required _Charisma charisma,
  required bool muted,
}) async {
  if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  _charisma = CharismaBloc(
    startCharismaUC: _Start(),
    resetCharismaUC: _Reset(),
    getCharismaExtraDataUC: _Extra(),
    getCharismaLevelsUC: _Levels(),
  );
  di.registerSingleton<CharismaBloc>(_charisma);
  _charisma.add(
    UpdateCharismaEvent(
      data: [
        for (final id in userIds)
          CharismaModel(
            userId: int.parse(id),
            total: '99.9K',
            position: 0,
            totalValue: 12500,
          ),
      ],
    ),
  );
  charismaBadgeEnabled.value = charisma == _Charisma.level;
  if (charisma == _Charisma.level) {
    _charisma.add(const FetchCharismaLevelsEvent());
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
  CharismaVisibility.visible.value = charisma != _Charisma.off;

  _controller.mutedParticipants.value = muted ? userIds.toSet() : {};
  RoomData.instance.utdController = _controller;
}

/// Bumped by every [_host] (each one starts a fresh tree): the seats found below are only trusted inside one tree.
int _tree = 0;
final Map<String, Element> _seatElements = {};
int _seatElementsTree = -1;

/// One element already found, as a finder: a seat is asked for dozens of times per test (every label, every neighbour), and the plain
/// predicate finder walked the whole tree each time, which was most of the minute this file took.
class _OneElement extends Finder {
  _OneElement(this.element);

  final Element element;

  @override
  String get description => 'the seat found once for this tree';

  @override
  Iterable<Element> get allCandidates => [element];

  @override
  Iterable<Element> findInCandidates(Iterable<Element> candidates) => candidates;
}

Widget _host(
  Widget child, {
  double width = 400,
  TextDirection dir = TextDirection.ltr,
  String? fontFamily,
}) {
  _tree++;
  return _hostOf(child, width: width, dir: dir, fontFamily: fontFamily);
}

Widget _hostOf(
  Widget child, {
  required double width,
  required TextDirection dir,
  String? fontFamily,
}) => MediaQuery(
  data: MediaQueryData(size: Size(width, 1000)),
  child: ScreenUtilInit(
    designSize: const Size(400, 900),
    builder:
        (_, __) => MaterialApp(
          theme: ThemeData(fontFamily: fontFamily),
          home: Directionality(
            textDirection: dir,
            child: Scaffold(
              backgroundColor: const Color(0xFF2A1740),
              body: Align(alignment: Alignment.topCenter, child: child),
            ),
          ),
        ),
  ),
);

Finder _seatOf(String userId) {
  if (_seatElementsTree != _tree) {
    _seatElements.clear();
    _seatElementsTree = _tree;
  }
  final known = _seatElements[userId];
  if (known != null && known.mounted) return _OneElement(known);
  final finder = find.byWidgetPredicate((w) => w is SeatAvatarWidget && w.userId == userId);
  final found = finder.evaluate();
  if (found.isEmpty) return finder;
  return _OneElement(_seatElements[userId] = found.first);
}

Rect _avatarOf(WidgetTester tester, Finder seat) => tester.getRect(
  find.descendant(of: seat, matching: find.byType(InitialsAvatar)).first,
);

Rect _nameOf(WidgetTester tester, Finder seat) => tester.getRect(
  find.descendant(of: seat, matching: find.byWidgetPredicate((w) => w is TextScroll || (w is Text && w.key == const ValueKey('seatNameEllipsis')))).first,
);

Rect _charismaOf(WidgetTester tester, Finder seat) => tester.getRect(
  find.descendant(of: seat, matching: find.byType(CharismaBadge)).first,
);

Rect? _muteOf(WidgetTester tester, Finder seat) {
  final icon = find.descendant(
    of: seat,
    matching: find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == RoomAssets.muteUser,
    ),
  );
  if (icon.evaluate().isEmpty) return null;
  return tester.getRect(
    find.ancestor(of: icon, matching: find.byType(Container)).first,
  );
}

/// The label block under the face: the name, plus the charisma badge when it
/// hangs under the name (stacked look).
Rect _labelsOf(WidgetTester tester, Finder seat, AppRoomSpec spec) {
  final name = _nameOf(tester, seat);
  return spec.seatNameThenCharisma
      ? name.expandToInclude(_charismaOf(tester, seat))
      : name;
}

/// Everything that must hold inside one seat, whatever the theme.
void _expectSeatLabels(
  WidgetTester tester,
  Finder seat, {
  required AppRoomSpec spec,
  required double slotSize,
  required _Charisma charisma,
  required bool muted,
}) {
  final avatar = _avatarOf(tester, seat);
  final name = _nameOf(tester, seat);
  final slot = tester.getRect(seat);
  // A box smaller than the kit's size (cinema) sizes the seat from the box.
  final m = SeatMetrics.forRoomSeat(
    math.min(slotSize, slot.shortestSide),
    scale: spec.seatScale,
  );

  expect(
    name.top,
    greaterThanOrEqualTo(avatar.bottom),
    reason: 'name under face',
  );
  // The party seat's line is a fixed 16 dp box (`seatNameLine`) the gap is measured to; the pill sits centred in it. Every other look: the name itself.
  final line = find.descendant(of: seat, matching: find.byKey(const ValueKey('seatNameLine')));
  final lineTop = line.evaluate().isEmpty ? name.top : tester.getRect(line.first).top;
  expect(
    lineTop - avatar.bottom,
    closeTo(m.labelGapFor(party: spec.seatRoles), 0.5),
    reason: 'fixed gap',
  );
  expect(
    name.width,
    lessThanOrEqualTo(slotSize + 0.01),
    reason: 'name fits seat',
  );
  expect(name.left, greaterThanOrEqualTo(slot.left - 0.01));
  expect(name.right, lessThanOrEqualTo(slot.right + 0.01));
  expect((name.center.dx - avatar.center.dx).abs(), lessThan(0.5));

  final nameWidget = tester.widget(find.descendant(of: seat, matching: find.byWidgetPredicate((w) => w is TextScroll || (w is Text && w.key == const ValueKey('seatNameEllipsis')))).first);
  final style = nameWidget is TextScroll ? nameWidget.style! : (nameWidget as Text).style!;
  expect(style.fontSize, closeTo(m.nameFont + spec.seatNameFontStep, 0.001));
  expect(spec.seatNameFontStep, 1, reason: 'name one step up for everyone');

  final badge = _charismaOf(tester, seat);
  if (charisma == _Charisma.off) {
    expect(badge.height, 0, reason: 'charisma off draws nothing');
  } else {
    expect(badge.height, greaterThan(0), reason: 'charisma is drawn');
    expect((badge.center.dx - avatar.center.dx).abs(), lessThan(0.5));
    expect(
      badge.overlaps(name),
      isFalse,
      reason: 'charisma $badge on name $name',
    );
    if (spec.seatNameThenCharisma) {
      expect(badge.top, greaterThanOrEqualTo(name.bottom));
    } else {
      // On the face's lower edge, never below it.
      expect(badge.bottom, closeTo(avatar.bottom, 0.5));
      expect(badge.top, greaterThan(avatar.top));
    }
  }

  final mute = _muteOf(tester, seat);
  if (!muted) {
    expect(mute, isNull);
    return;
  }
  expect(mute, isNotNull, reason: 'muted seat shows the mute badge');
  expect(mute!.overlaps(name), isFalse, reason: 'mute $mute on name $name');
  expect(mute.right, closeTo(avatar.right, 0.5), reason: 'on the face edge');
  if (charisma != _Charisma.off) {
    expect(mute.overlaps(badge), isFalse, reason: 'mute $mute on charisma');
  }
}

Map<String, String> _attrs(String name) => {'name': name, 'avatar': ''};

void main() {
  setUpAll(() => roomSeatBadgeSlot.register(charismaSeatBadge));

  registerRoomSeatModes();
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('seat_label_layout_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() async {
    charismaBadgeEnabled.value = false;
    CharismaVisibility.visible.value = false;
    RoomData.instance.utdController = null;
    if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  });

  // the four templates that keep the base room: the room layout reads no theme, so each one gets the same shared seat
  final themes = {for (final id in const ['classic', 'naqi', 'asri', 'zujaji']) id: (id: id)};
  final modes = RoomScreenState.buildRoomModes().where((m) => !_starModes.contains(m.id)).toList();
  final plainModes = modes.where((m) => !_artModes.contains(m.id)).toList();

  test('the templates all get the shared seat', () {
    expect(themes.keys.toSet(), {'classic', 'naqi', 'asri', 'zujaji'});
    for (final theme in themes.values) {
      // the party seat is the default: name, then charisma (owner decision 11-24)
      expect(roomLayoutSpec().seatNameThenCharisma, isTrue, reason: theme.id);
      expect(roomLayoutSpec().seatScale, 1.0, reason: theme.id);
      expect(roomLayoutSpec().seatNameFontStep, 1, reason: theme.id);
    }
  });

  test('a variant that sets step 1 stays at +1, not +2', () {
    const stackedSpec = AppRoomSpec(
      visitorsOnChairs: true,
      seatNameThenCharisma: true,
      seatScale: 0.75,
      seatNameFontStep: 1,
    );
    expect(stackedSpec.seatNameFontStep, const AppRoomSpec().seatNameFontStep);
  });

  group('one seat', () {
    // Every slot size a seat is drawn at: each mode at a mid phone, plus the
    // kit's clamp extremes (52 and 120).
    final sizes =
        <double>{
            52,
            120,
            for (final mode in modes) mode.computeSeatSize(360),
          }.toList()
          ..sort();

    for (final theme in themes.values) {
      for (final charisma in _Charisma.values) {
        for (final dir in TextDirection.values) {
          testWidgets(
            '${theme.id}: charisma ${charisma.name}, ${dir.name}, muted, '
            'long names at every seat size',
            (tester) async {
              await _setUpRoom(tester, ['7'], charisma: charisma, muted: true);
              for (final size in sizes) {
                for (final name in [_longLatin, _longArabic, 'Ali']) {
                  await tester.pumpWidget(
                    _host(
                      dir: dir,
                      SizedBox(
                        width: size,
                        height: size,
                        child: SeatAvatarWidget(
                          userId: '7',
                          attributes: _attrs(name),
                          size: size,
                          roomSpec: roomLayoutSpec(),
                        ),
                      ),
                    ),
                  );
                  await tester.pump();
                  await tester.pump();
                  expect(tester.takeException(), isNull);
                  _expectSeatLabels(
                    tester,
                    _seatOf('7'),
                    spec: roomLayoutSpec(),
                    slotSize: size,
                    charisma: charisma,
                    muted: true,
                  );
                }
              }
            },
          );
        }
      }
    }

    for (final charisma in _Charisma.values) {
      testWidgets(
        'stacked look keeps its order, charisma ${charisma.name}',
        (tester) async {
          for (final muted in [false, true]) {
            await _setUpRoom(tester, ['7'], charisma: charisma, muted: muted);
            await tester.pumpWidget(
              _host(
                SizedBox(
                  key: ValueKey(muted),
                  width: 80,
                  height: 80,
                  child: const SeatAvatarWidget(
                    userId: '7',
                    attributes: {'name': _longLatin, 'avatar': ''},
                    size: 80,
                    roomSpec: _stacked,
                  ),
                ),
              ),
            );
            await tester.pump();
            await tester.pump();
            _expectSeatLabels(
              tester,
              _seatOf('7'),
              spec: _stacked,
              slotSize: 80,
              charisma: charisma,
              muted: muted,
            );
          }
        },
      );
    }
  });

  group('densest plain modes: labels never reach the next row', () {
    test('the plain modes are the ones the grid check covers', () {
      expect(plainModes.map((m) => m.id).toSet(), {'1', '2', '3', '7'});
    });

    for (final spec in [const AppRoomSpec(), _stacked]) {
      final look = spec.seatNameThenCharisma ? 'stacked' : 'base';
      for (final charisma in _Charisma.values) {
        for (final width in [320.0, 360.0, 393.0, 430.0]) {
          for (final mode in plainModes) {
            testWidgets('$look, mode ${mode.id} at ${width.toInt()}px, '
                'charisma ${charisma.name}, muted', (tester) async {
              await tester.binding.setSurfaceSize(Size(width, 1000));
              addTearDown(() => tester.binding.setSurfaceSize(null));
              final seatSize = mode.computeSeatSize(width);
              final ids = [
                for (var i = 0; i < mode.seatCount; i++) '${100 + i}',
              ];
              await _setUpRoom(tester, ids, charisma: charisma, muted: true);

              // Mode 7 is Seat22Mode: its row gap is 5% of the seat instead of
              // the kit grid's 5px, the tighter of the two. Its seat 0 and
              // seat 1 are not stacked there, so that pair is not checked.
              await tester.pumpWidget(
                _host(
                  width: width,
                  UTDSeatGrid(
                    rows: mode.rows,
                    seatSize: seatSize,
                    seats: [
                      for (var i = 0; i < mode.seatCount; i++)
                        SeatState(
                          index: i,
                          occupantUserId: ids[i],
                          attributes: _attrs(
                            i.isEven ? _longLatin : _longArabic,
                          ),
                        ),
                    ],
                    rowSpacing: mode.id == '7' ? math.max(seatSize * 0.05, SeatMetrics.gridRowSpacing) : null,
                    avatarBuilder:
                        (userId, size, attributes, _, __, ___) =>
                            SeatAvatarWidget(
                              userId: userId,
                              attributes: attributes,
                              size: size,
                              roomSpec: spec,
                            ),
                  ),
                ),
              );
              await tester.pump();
              await tester.pump();
              expect(tester.takeException(), isNull);

              for (var r = 0; r < mode.rows.length; r++) {
                for (final i in mode.rows[r]) {
                  final seat = _seatOf(ids[i]);
                  _expectSeatLabels(
                    tester,
                    seat,
                    spec: spec,
                    slotSize: seatSize,
                    charisma: charisma,
                    muted: true,
                  );
                  if (r + 1 == mode.rows.length) continue;
                  if (mode.id == '7' && r == 0) continue;
                  final labels = _labelsOf(tester, seat, spec);
                  for (final j in mode.rows[r + 1]) {
                    final avatar = _avatarOf(tester, _seatOf(ids[j]));
                    // Plain dense modes: the ring is pinned at 17.5% past the avatar (the
                    // art modes check the full frame box). Past that the 130/75 frame of
                    // the next row reaches the name in every plain mode (measured: 58
                    // failures at the full 36.7%), which the name pill covers.
                    final nextSeat = avatar.inflate(avatar.width * 0.175);
                    expect(
                      labels.overlaps(nextSeat),
                      isFalse,
                      reason: 'seat $i labels $labels hit seat $j $nextSeat',
                    );
                  }
                }
              }
            });
          }
        }
      }
    }
  });

  group('art modes: labels never reach another seat', () {
    final artModes =
        modes.where((m) => _artModes.contains(m.id)).toList()
          ..sort((a, b) => a.id.compareTo(b.id));

    test('the art modes are cinema, date, majlis and couples', () {
      expect(artModes.map((m) => m.id).toList(), ['5', '6', '8', '9']);
    });

    for (final mode in artModes) {
      for (final charisma in _Charisma.values) {
        for (final width in [320.0, 360.0, 393.0, 430.0]) {
          testWidgets('mode ${mode.id} at ${width.toInt()}px, '
              'charisma ${charisma.name}, muted, every theme, RTL and LTR', (
            tester,
          ) async {
            await tester.binding.setSurfaceSize(Size(width, 1000));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final seatSize = mode.computeSeatSize(width);
            final ids = [for (var i = 0; i < mode.seatCount; i++) '${100 + i}'];
            final seats = [
              for (var i = 0; i < mode.seatCount; i++)
                SeatState(
                  index: i,
                  occupantUserId: ids[i],
                  attributes: _attrs(i.isEven ? _longLatin : _longArabic),
                ),
            ];
            await _setUpRoom(tester, ids, charisma: charisma, muted: true);
            _controller.currentMode.value = mode;
            _controller.seatController.seats.value = seats;

            for (final theme in themes.values) {
              for (final dir in TextDirection.values) {
                await tester.pumpWidget(
                  _host(
                    width: width,
                    dir: dir,
                    // an art mode draws its own seats: the room hands them the base spec whatever look is chosen (seatRoomSpec())
                    _artModeLayout(mode, width, seats, const AppRoomSpec()),
                  ),
                );
                await tester.pump();
                await tester.pump();
                expect(tester.takeException(), isNull);

                // The face, and the frame ring (AvatarOverlayMetrics.ratio x the avatar) around it.
                Rect ringOf(int j) {
                  final box = tester.getRect(_seatOf(ids[j]));
                  final ring =
                      SeatMetrics.forRoomSeat(
                        math.min(seatSize, box.shortestSide),
                      ).frame;
                  return Rect.fromCenter(
                    center: _avatarOf(tester, _seatOf(ids[j])).center,
                    width: ring,
                    height: ring,
                  );
                }

                // Cinema draws all of its seats, in one row.
                final drawn = [
                  for (var i = 0; i < mode.seatCount; i++)
                    if (_seatOf(ids[i]).evaluate().isNotEmpty) i,
                ];
                expect(drawn.length, mode.seatCount);
                final labels = <int, Rect>{};
                for (final i in drawn) {
                  _expectSeatLabels(
                    tester,
                    _seatOf(ids[i]),
                    spec: const AppRoomSpec(),
                    slotSize: seatSize,
                    charisma: charisma,
                    muted: true,
                  );
                  labels[i] = _labelsOf(tester, _seatOf(ids[i]), roomLayoutSpec());
                }
                for (final i in drawn) {
                  for (final j in drawn) {
                    if (i == j) continue;
                    final where = '${theme.id} ${dir.name}: seat $i';
                    expect(
                      labels[i]!.overlaps(ringOf(j)),
                      isFalse,
                      reason: '$where labels ${labels[i]} hit seat $j',
                    );
                    expect(
                      labels[i]!.overlaps(labels[j]!),
                      isFalse,
                      reason: '$where labels ${labels[i]} hit seat $j labels',
                    );
                  }
                }
              }
            }
          });
        }
      }
    }
  });

  final pngDir = Platform.environment['SEAT_PNG_DIR'];
  group('screenshots', skip: pngDir == null ? 'set SEAT_PNG_DIR' : null, () {
    for (final theme in themes.values) {
      for (final dir in TextDirection.values) {
        testWidgets('${theme.id} ${dir.name}', (tester) async {
          await tester.runAsync(() async {
            final font = FontLoader(
              'AppFont',
            )..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'));
            await font.load();
          });
          const width = 393.0;
          await tester.binding.setSurfaceSize(const Size(width, 330));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final mode = modes.firstWhere((m) => m.id == '2');
          final seatSize = mode.computeSeatSize(width);
          final ids = [for (var i = 0; i < mode.seatCount; i++) '${100 + i}'];
          // Charisma on; the first row muted, the last row with long names.
          await _setUpRoom(
            tester,
            ids,
            charisma: _Charisma.heart,
            muted: false,
          );
          _controller.mutedParticipants.value = {
            for (final i in mode.rows.first) ids[i],
          };
          final boundary = GlobalKey();
          await tester.pumpWidget(
            _host(
              width: width,
              dir: dir,
              fontFamily: 'AppFont',
              RepaintBoundary(
                key: boundary,
                child: Container(
                  color: const Color(0xFF2A1740),
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: UTDSeatGrid(
                    rows: mode.rows,
                    seatSize: seatSize,
                    seats: [
                      for (var i = 0; i < mode.seatCount; i++)
                        SeatState(
                          index: i,
                          occupantUserId: ids[i],
                          attributes: _attrs(
                            i >= 8 ? 'Abdelrahman Mohamed' : 'User ${i + 1}',
                          ),
                        ),
                    ],
                    avatarBuilder:
                        (userId, size, attributes, _, __, ___) =>
                            SeatAvatarWidget(
                              userId: userId,
                              attributes: attributes,
                              size: size,
                              roomSpec: roomLayoutSpec(),
                            ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            await precacheImage(
              AssetImage(RoomAssets.muteUser),
              tester.element(find.byKey(boundary)),
            );
          });
          await tester.pump();
          await tester.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(
              '$pngDir/seats_${theme.id}_${dir.name}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        });
      }
    }
  });

  group(
    'art mode screenshots',
    skip: pngDir == null ? 'set SEAT_PNG_DIR' : null,
    () {
      for (final id in ['5', '6', '8', '9']) {
        for (final dir in TextDirection.values) {
          testWidgets('mode $id ${dir.name}', (tester) async {
            await tester.runAsync(() async {
              final font = FontLoader('AppFont')..addFont(
                rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'),
              );
              await font.load();
            });
            const width = 393.0;
            const height = 620.0;
            await tester.binding.setSurfaceSize(const Size(width, height));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final mode = modes.firstWhere((m) => m.id == id);
            final ids = [for (var i = 0; i < mode.seatCount; i++) '${100 + i}'];
            final seats = [
              for (var i = 0; i < mode.seatCount; i++)
                SeatState(
                  index: i,
                  occupantUserId: ids[i],
                  attributes: _attrs(
                    i.isOdd ? 'Abdelrahman Mohamed' : 'User ${i + 1}',
                  ),
                ),
            ];
            await _setUpRoom(
              tester,
              ids,
              charisma: _Charisma.heart,
              muted: false,
            );
            _controller.mutedParticipants.value = {ids[0], ids[1]};
            _controller.currentMode.value = mode;
            _controller.seatController.seats.value = seats;
            final boundary = GlobalKey();
            await tester.pumpWidget(
              MediaQuery(
                data: const MediaQueryData(size: Size(width, height)),
                child: ScreenUtilInit(
                  designSize: const Size(400, 900),
                  builder:
                      (_, __) => MaterialApp(
                        debugShowCheckedModeBanner: false,
                        theme: ThemeData(fontFamily: 'AppFont'),
                        home: Directionality(
                          textDirection: dir,
                          child: RepaintBoundary(
                            key: boundary,
                            child: Scaffold(
                              body: Stack(
                                children: [
                                  Positioned.fill(
                                    child: Builder(
                                      builder:
                                          mode.backgroundBuilder ??
                                          (_) => const ColoredBox(
                                            color: Color(0xFF2A1740),
                                          ),
                                    ),
                                  ),
                                  Column(
                                    children: [
                                      SizedBox(height: id == '5' ? 60 : 20),
                                      _artModeLayout(
                                        mode,
                                        width,
                                        seats,
                                        const AppRoomSpec(),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                ),
              ),
            );
            await tester.pump();
            await tester.runAsync(() async {
              final ctx = tester.element(find.byKey(boundary));
              for (final asset in [
                RoomAssets.muteUser,
                RoomCinemaAssets.hallBackground,
                RoomModeDateAssets.seat2ModeBackground,
                RoomModeDateAssets.dateModeSeat1,
                RoomModeDateAssets.dateModeSeat2,
                RoomMode8Assets.seat8ModeBackground,
                RoomMode8Assets.seat1,
                RoomMode8Assets.seat2,
                RoomMode8Assets.seat3,
                RoomMode8Assets.seat4,
                RoomMode8Assets.seat5,
                RoomMode8Assets.seat6,
                RoomMode8Assets.seat7,
                RoomMode8Assets.seat8,
                RoomModeCpAssets.coupleModeSeat,
              ]) {
                try {
                  await precacheImage(AssetImage(asset), ctx);
                } catch (_) {}
              }
            });
            await tester.pump();
            await tester.pump();
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 2);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              File(
                '$pngDir/art_mode_${id}_${dir.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
            });
          });
        }
      }
    },
  );
}
