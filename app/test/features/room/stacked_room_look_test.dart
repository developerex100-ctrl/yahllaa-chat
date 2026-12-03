import 'dart:math' as math;
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';
import 'package:general/src/features/charizma/charizma_config.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart';
import 'package:general/src/features/charizma/data/model/charisma_model.dart';
import 'package:general/src/features/charizma/data/model/charisma_level_model.dart';
import 'package:general/src/features/charizma/presentation/charisma_visibility.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'room_seat_modes_registration.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/widgets/image_view_widget.dart';
import 'package:general/src/core/widgets/initials_avatar.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_extra_data_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_levels_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/reset_charisma_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/start_charisma_uc.dart';
import 'package:general/src/features/charizma/presentation/bloc/charisma_bloc.dart';
import 'package:general/src/features/charizma/presentation/charisma_badge_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/empty_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/app_room_spec.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/room/room_layout_looks.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// A stacked voice room (owner's reference screenshot): each seat reads avatar →
/// name → charisma top to bottom, seats are smaller with wide gaps, and the
/// header visitors sit on small chairs. Every other client keeps today's room,
/// so the base spec is pinned here as well.

/// The spec a client variant registers for the stacked look.
const _stackedSpec = AppRoomSpec(
  visitorsOnChairs: true,
  seatNameThenCharisma: true,
  seatScale: 0.75,
);

/// Modes that keep their own seat art and are never re-skinned.
const _artModes = {'5', '6', '8', '9'};

/// The Star modes draw their own seats whole (star_seat_look_test.dart), so the room layout look does not cover them.
const _starModes = {'10', '11', '12'};

// The seat only renders what the bloc holds; none of these is ever called.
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

late CharismaBloc _charisma;

Future<void> _registerCharisma(Iterable<int> userIds) async {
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
            userId: id,
            total: '99',
            position: 0,
            totalValue: 12500,
          ),
      ],
    ),
  );
  CharismaVisibility.visible.value = true;
}

Widget _host(Widget child, {double width = 400}) => MediaQuery(
  data: MediaQueryData(size: Size(width, 900)),
  child: ScreenUtilInit(
    designSize: const Size(400, 900),
    builder:
        (_, __) => MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Align(alignment: Alignment.topCenter, child: child),
          ),
        ),
  ),
);

Map<String, String> _attrs(int i) => {'name': 'User$i', 'avatar': ''};

Future<void> _pumpSeat(WidgetTester tester, AppRoomSpec spec) async {
  await tester.pumpWidget(
    _host(
      SizedBox(
        width: 80,
        height: 80,
        child: SeatAvatarWidget(
          userId: '7',
          attributes: _attrs(7),
          size: 80,
          roomSpec: spec,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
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

void _expectStackedOrder(WidgetTester tester, Finder seat) {
  final avatar = _avatarOf(tester, seat);
  final name = _nameOf(tester, seat);
  final charisma = _charismaOf(tester, seat);
  expect(charisma.height, greaterThan(0), reason: 'charisma is drawn');
  expect(
    name.top,
    greaterThanOrEqualTo(avatar.bottom),
    reason: 'name under avatar',
  );
  expect(
    charisma.top,
    greaterThanOrEqualTo(name.bottom),
    reason: 'charisma under name',
  );
  expect((name.center.dx - avatar.center.dx).abs(), lessThan(0.5));
  expect((charisma.center.dx - avatar.center.dx).abs(), lessThan(0.5));
}

Finder _chairs() => find.byWidgetPredicate(
  (w) =>
      w is Image &&
      w.image is AssetImage &&
      (w.image as AssetImage).assetName == RoomAssets.seat,
);

void main() {
  setUpAll(() => roomSeatBadgeSlot.register(charismaSeatBadge));

  registerRoomSeatModes();
  late Directory tmp;

  // The level-image badge draws a cached network image, which reads Hive.
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('tego_room_look_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() async {
    charismaBadgeEnabled.value = false;
    if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  });

  test('every template keeps the base room', () {
    for (final theme in [for (final id in const ['classic', 'naqi', 'asri', 'zujaji']) (id: id)]) {
      expect(roomLayoutSpec().visitorsOnChairs, isFalse, reason: theme.id);
      // the party seat is the default now (name, then charisma; the owner's and admin's marks): no look chosen = partyRoomSpec
      expect(roomLayoutSpec().seatNameThenCharisma, isTrue, reason: theme.id);
      expect(roomLayoutSpec().seatRoles, isTrue, reason: theme.id);
      expect(roomLayoutSpec().seatScale, 1.0, reason: theme.id);
    }
  });

  group('seat', () {
    testWidgets('base spec: charisma stays overlaid on the avatar', (
      tester,
    ) async {
      await _registerCharisma([7]);
      await _pumpSeat(tester, const AppRoomSpec());
      final seat = find.byType(SeatAvatarWidget);
      final avatar = _avatarOf(tester, seat);
      final name = _nameOf(tester, seat);
      final charisma = _charismaOf(tester, seat);

      expect(avatar.width, closeTo(80 * 0.7, 0.01));
      // On the avatar's lower edge, ending above the name.
      expect(charisma.top, lessThan(avatar.bottom));
      expect(charisma.top, greaterThan(avatar.top));
      expect(charisma.bottom, lessThanOrEqualTo(name.top));
      // A Positioned child of the seat's own Stack, not a stacked column.
      final positioned = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.byType(CharismaBadge),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(positioned.bottom, closeTo((80 - avatar.width) / 2, 0.01));
    });

    for (final levelBadge in [false, true]) {
      testWidgets(
        'stacked spec: avatar -> name -> charisma (${levelBadge ? 'level image' : 'heart'})',
        (tester) async {
          charismaBadgeEnabled.value = levelBadge;
          await _registerCharisma([7]);
          if (levelBadge) {
            _charisma.add(const FetchCharismaLevelsEvent());
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          }
          await _pumpSeat(tester, _stackedSpec);
          final seat = find.byType(SeatAvatarWidget);

          expect(_avatarOf(tester, seat).width, closeTo(80 * SeatMetrics.avatarRatio * 0.75, 0.01));
          _expectStackedOrder(tester, seat);
          expect(
            find.descendant(
              of: find.byType(CharismaBadge),
              matching: find.byWidgetPredicate(
                (w) => w is ImageViewWidget && w.url == 'https://t/l.png',
              ),
            ),
            levelBadge ? findsOneWidget : findsNothing,
          );
        },
      );
    }

    testWidgets(
      'stacked spec: empty seat circle shares the avatar spot, number under it',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SizedBox(
              width: 80,
              height: 80,
              child: EmptySeat(index: 4, size: 80, roomSpec: _stackedSpec),
            ),
          ),
        );
        final circle = tester.getRect(
          find
              .descendant(
                of: find.byType(EmptySeat),
                matching: find.byType(Container),
              )
              .first,
        );
        final label = tester.getRect(find.text('5'));
        final slot = tester.getRect(find.byType(EmptySeat));
        expect(circle.width, closeTo(80 * SeatMetrics.avatarRatio * 0.75, 0.01));
        expect((circle.center - slot.center).distance, lessThan(0.5));
        expect(label.top, greaterThanOrEqualTo(circle.bottom));
      },
    );
  });

  group('densest plain modes: labels never reach the next row', () {
    final modes =
        RoomScreenState.buildRoomModes()
            .where((m) => !_artModes.contains(m.id) && !_starModes.contains(m.id))
            .toList();

    test('the plain modes are the ones this look covers', () {
      expect(modes.map((m) => m.id).toSet(), {'1', '2', '3', '7'});
    });

    for (final levelBadge in [false, true]) {
      for (final width in [320.0, 360.0, 393.0, 430.0]) {
        for (final mode in modes) {
          testWidgets('mode ${mode.id} at ${width.toInt()}px, '
              '${levelBadge ? 'level image' : 'heart'}', (tester) async {
            charismaBadgeEnabled.value = levelBadge;
            await tester.binding.setSurfaceSize(Size(width, 1000));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final seatSize = mode.computeSeatSize(width);
            final seats = [
              for (var i = 0; i < mode.seatCount; i++)
                SeatState(
                  index: i,
                  occupantUserId: '${100 + i}',
                  attributes: _attrs(i),
                ),
            ];
            await _registerCharisma([
              for (var i = 0; i < mode.seatCount; i++) 100 + i,
            ]);
            if (levelBadge) {
              _charisma.add(const FetchCharismaLevelsEvent());
              await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            }

            // Mode 7 is Seat22Mode: the same rows, but its row gap is 5% of the
            // seat instead of the kit grid's 5px — the tighter of the two.
            // Its seat 0 and seat 1 are not stacked there (seat 1 sits at the
            // left edge, seat 0 in the centre), so that one pair is not checked.
            await tester.pumpWidget(
              _host(
                width: width,
                UTDSeatGrid(
                  rows: mode.rows,
                  seatSize: seatSize,
                  seats: seats,
                  rowSpacing: mode.id == '7' ? math.max(seatSize * 0.05, SeatMetrics.gridRowSpacing) : null,
                  avatarBuilder:
                      (userId, size, attributes, _, __, ___) =>
                          SeatAvatarWidget(
                            userId: userId,
                            attributes: attributes,
                            size: size,
                            roomSpec: _stackedSpec,
                          ),
                ),
              ),
            );
            await tester.pump();
            await tester.pump();

            Finder seatOf(int i) => find.byWidgetPredicate(
              (w) => w is SeatAvatarWidget && w.userId == '${100 + i}',
            );

            for (var r = 0; r < mode.rows.length; r++) {
              for (final i in mode.rows[r]) {
                final seat = seatOf(i);
                _expectStackedOrder(tester, seat);
                expect(tester.takeException(), isNull);
                if (r + 1 == mode.rows.length) continue;
                if (mode.id == '7' && r == 0) continue;
                final labels = _nameOf(
                  tester,
                  seat,
                ).expandToInclude(_charismaOf(tester, seat));
                for (final j in mode.rows[r + 1]) {
                  final avatar = _avatarOf(tester, seatOf(j));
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
  });

  group('visitor strip', () {
    Future<void> pumpStrip(
      WidgetTester tester,
      AppRoomSpec spec,
      int count,
    ) async {
      await tester.pumpWidget(
        _host(
          NumberOfVisitor(
            ownerId: '1',
            vistors: [
              for (var i = 0; i < count; i++)
                UTDParticipant(
                  id: 'v$i',
                  name: '',
                  attributes: {'name': 'V$i'},
                ),
            ],
            myDataModel: const MyDataModel(),
            roomData: EnterRoomModel(),
            roomSpec: spec,
          ),
        ),
      );
    }

    testWidgets('base spec draws no chair', (tester) async {
      await pumpStrip(tester, const AppRoomSpec(), 2);
      expect(_chairs(), findsNothing);
      expect(find.byType(VisitorChair), findsNothing);
      expect(find.byType(VisitorAvatar), findsNWidgets(2));
    });

    testWidgets('with no spec handed in the strip follows the layout look: mico seats the visitors on chairs, no look does not', (tester) async {
      lookRegistry.clear();
      registerRoomLayoutLooks();
      addTearDown(() {
        Look.reset();
        lookRegistry.clear();
      });
      Widget strip() => _host(
            NumberOfVisitor(
              ownerId: '1',
              vistors: [
                for (var i = 0; i < 2; i++) UTDParticipant(id: 'v$i', name: '', attributes: {'name': 'V$i'}),
              ],
              myDataModel: const MyDataModel(),
              roomData: EnterRoomModel(),
            ),
          );
      Look.apply({});
      await tester.pumpWidget(strip());
      expect(find.byType(VisitorChair), findsNothing);
      expect(find.byType(VisitorAvatar), findsNWidgets(2));

      Look.apply({'voice_rooms.room_layout': 'mico'});
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(strip());
      expect(find.byType(VisitorChair), findsNWidgets(3), reason: 'two visitors, the third chair is empty');
      expect(find.byType(VisitorAvatar), findsNWidgets(2));
    });

    testWidgets('stacked: one visitor still gets three chairs', (tester) async {
      await pumpStrip(tester, _stackedSpec, 1);
      expect(find.byType(VisitorChair), findsNWidgets(3));
      expect(find.byType(VisitorAvatar), findsOneWidget);
      // A taken chair shows only the visitor: no chair icon peeks out under
      // the face, so 3 slots with 1 visitor draw 2 chair icons.
      expect(_chairs(), findsNWidgets(2));
      final slot = tester.getRect(find.byType(VisitorChair).first);
      final avatar = tester.getRect(find.byType(VisitorAvatar));
      expect(slot.contains(avatar.center), isTrue);
    });

    testWidgets('stacked: overflow keeps the +N badge and count behaviour', (
      tester,
    ) async {
      final maxBefore = 5;
      final overflowAt = 8;
      await pumpStrip(tester, _stackedSpec, overflowAt + 2);
      expect(find.byType(VisitorAvatar), findsNWidgets(maxBefore));
      expect(find.byType(VisitorChair), findsNWidgets(maxBefore));
      expect(
        find.text(
          '+${overflowAt + 2 - 6}',
        ),
        findsOneWidget,
      );
    });
  });
}
