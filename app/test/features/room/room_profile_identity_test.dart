// The small profile sheet draws the identity block (ID, flag, age and gender, level, medals, the couple's card) through the base's
// identity row: the special ID instead of the long account number, the real age, the level, no "medal" / "gift" heading, nothing asked twice.
// Goldens are kept in `goldens/room_profile_identity/`. Renew them with: flutter test test/features/room/room_profile_identity_test.dart --update-goldens
import 'package:dartz/dartz.dart' show Right;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/entities/user_profile_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/data/model/extra_profile_data_model.dart';
import 'package:general/src/features/room/domain/use_case/extra_profile_data_uc.dart';
import 'package:general/src/features/room/presentation/component/profile/bloc/extra_data_profile_bloc.dart';
import 'package:general/src/features/room/presentation/component/profile/user_room_profile.dart';
import 'package:general/src/features/room/presentation/component/profile/widgets/room_profile_identity.dart';

import '../../support/golden_fonts.dart';

const _full = UserInRoomModel(
  id: 7,
  name: 'Nour',
  uid: '9000101',
  publicId: '222',
  age: 27,
  gender: 2,
  countryIso: 'EG',
  senderLevel: 6,
);
const _bare = UserInRoomModel(id: 8, name: 'Sam', uid: '9000008', publicId: '9000008');

void _fill() {
  Places.register(
    'user.flag',
    PlaceEntry(id: 'test_flag', data: {
      'builder': (BuildContext c, Map<String, Object?> a) =>
          Container(width: a['width'] as double, height: a['height'] as double, decoration: BoxDecoration(color: const Color(0xFFCE1126), borderRadius: BorderRadius.circular(2))),
    }),
  );
  identityChips.register(IdentityChipEntry(
    id: 'tail',
    order: 40,
    builder: (context, subject, style) {
      final n = subject.extras.object('level')?['sender_level'];
      return n == null ? null : IdentityChipContent(ltr: true, leading: Icon(Icons.stars_rounded, size: style.iconSize.w), label: 'Lv.$n');
    },
  ));
  identityStrip.register(IdentityStripEntry(
    id: 'medals',
    order: 10,
    builder: (context, subject) {
      final items = subject.extras.raw('achievement_images');
      return items is List && items.isNotEmpty ? [for (final _ in items) Container(decoration: const BoxDecoration(color: Color(0xFFE0A100), shape: BoxShape.circle))] : null;
    },
  ));
  identityCards.register(IdentityCardEntry(
    id: 'cp',
    order: 10,
    builder: (context, subject, size) => subject.extras.object('cp') == null
        ? null
        : Container(
            height: size.height,
            margin: const EdgeInsets.only(top: 16),
            decoration: BoxDecoration(color: const Color(0xFF8B5CF6), borderRadius: BorderRadius.circular(16)),
            child: size.title ? const Text('CP card heading') : null,
          ),
  ));
}

Widget _app(Widget child, TextDirection dir) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
        builder: (context, c) => Directionality(
          textDirection: dir,
          child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'AppFont', fontFamilyFallback: ['NotoSansArabic']), child: c!),
        ),
        home: Scaffold(backgroundColor: AppRole.surface, body: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    );

class _Extra implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) async => const Right(
        BaseResponse(
          success: true,
          message: '',
          data: ExtraProfileDataModel(achievementImages: ['m1', 'm2'], cp: {'x': 1}),
        ),
      );
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _ExtraFamily implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) async => const Right(
        BaseResponse(
          success: true,
          message: '',
          data: ExtraProfileDataModel(raw: {'family_data': {'id': 4, 'family_name': 'Lions'}}),
        ),
      );
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The family feature's card, registered the way it registers it: it draws from the `family_data` the subject carries, nothing else.
void _familyCard() => identityCards.register(IdentityCardEntry(
      id: 'family_test',
      order: 20,
      builder: (context, subject, size) {
        final family = subject.extras.object('family_data');
        return family == null ? null : Text('family:${family['family_name']}', key: const ValueKey('family_card'), textDirection: TextDirection.ltr);
      },
    ));

void _shownIdFiller() {
  String shown(UserExtras e) => e.text('shown_id') ?? '';
  Places.register(publicIdPlace, PlaceEntry(id: 'test_pid', data: {'shown': shown}));
}

const _levelExtras = UserExtras({
  'level': {'sender_level': 6},
  'shown_id': '222',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadGoldenFonts());
  setUp(_fill);
  tearDown(() {
    Places.clear();
    identityChips.clear();
    identityStrip.clear();
    identityCards.clear();
    AppThemeMode.setForTest(null);
  });

  test('the subject carries the shown ID, never the account uid, with the real age, the level and the medals', () {
    final subject = roomProfileSubject(_full, medals: const ['a.png', 'b.png'], cp: const {'x': 1});
    expect(subject.publicId, '222');
    expect(subject.publicId, isNot('9000101'));
    expect(subject.age, 27);
    expect(subject.gender, 2);
    expect(subject.flagIso, 'EG');
    expect(subject.extras.object('level')?['sender_level'], 6);
    expect(subject.extras.raw('achievement_images'), ['a.png', 'b.png']);
    expect(subject.extras.object('cp'), isNotNull);
  });

  test('an old cached copy without the shown ID falls back to uid, and the model keeps the new fields through the cache', () {
    expect(const UserInRoomModel(uid: '55').shownId, '55');
    final back = UserInRoomModel.fromRawJson(_full.toRawJson());
    expect(back.publicId, '222');
    expect(back.senderLevel, 6);
    expect(back.age, 27);
  });

  testWidgets('the special ID shows instead of the long one, the age is real, the level chip is there', (tester) async {
    await tester.pumpWidget(_app(const RoomProfileIdentityView(user: _full), TextDirection.ltr));
    await tester.pump();
    expect(find.textContaining('222'), findsWidgets);
    expect(find.textContaining('9000101'), findsNothing);
    expect(find.text('27'), findsOneWidget);
    expect(find.text('Lv.6'), findsOneWidget);
  });

  testWidgets('a user with no age shows no 0, and no medals or couple draws nothing under the row', (tester) async {
    await tester.pumpWidget(_app(const RoomProfileIdentityView(user: _bare), TextDirection.ltr));
    await tester.pump();
    expect(find.text('0'), findsNothing);
    expect(find.textContaining('9000008'), findsWidgets);
    expect(find.text('Lv.6'), findsNothing);
    expect(tester.getSize(find.byType(IdentityStrip)).height, 0);
    expect(tester.getSize(find.byType(IdentityCard)).height, 0);
  });

  testWidgets('no heading word is drawn; medals and the couple sit under the row', (tester) async {
    await tester.pumpWidget(_app(RoomProfileIdentityView(user: _full, medals: const ['a', 'b', 'c'], cp: const {'x': 1}), TextDirection.ltr));
    await tester.pump();
    for (final word in ['Medal', 'Gift', 'CP']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
    final row = tester.getRect(find.byType(IdentityRow).last).bottom;
    expect(tester.getRect(find.byType(IdentityStrip)).top, greaterThanOrEqualTo(row));
    expect(tester.getRect(find.byType(IdentityCard)).top, greaterThanOrEqualTo(tester.getRect(find.byType(IdentityStrip)).bottom));
  });

  test('a user answer carries the real age, the sender level and the shown ID (not the uid) into the room model', () {
    _shownIdFiller();
    final model = UserInRoomModel.fromUserEntity(const UserEntity(id: 7, name: 'Nour', profile: UserProfileEntity(age: 27, gender: 2), extras: _levelExtras));
    expect(model.age, 27);
    expect(model.senderLevel, 6);
    expect(model.publicId, '222');
    expect(model.uid, '7');
    expect(model.shownId, '222');
    expect(UserInRoomModel.fromUserEntity(const UserEntity(id: 9)).senderLevel, 0);
  });

  test('my own data carries the real age, the level and the shown ID into the room model', () {
    _shownIdFiller();
    final model = UserInRoomModel.fromMyData(const MyDataEntity(id: 7, profile: UserProfileEntity(age: 31), extras: _levelExtras));
    expect(model.age, 31);
    expect(model.senderLevel, 6);
    expect(model.publicId, '222');
    expect(model.uid, '7');
  });

  test('my card takes the special ID MyData holds now, not the cached uid', () {
    _shownIdFiller();
    const cached = UserInRoomModel(id: 7, uid: '7', publicId: '7');
    expect(withMyIdLook(cached, const MyDataEntity(id: 7, extras: _levelExtras)).publicId, '222');
    expect(withMyIdLook(cached, const MyDataEntity(id: 7)).publicId, '7');
  });

  testWidgets('a card that honours the size draws no heading in the sheet', (tester) async {
    await tester.pumpWidget(_app(const RoomProfileIdentityView(user: _full, cp: {'x': 1}), TextDirection.ltr));
    await tester.pump();
    expect(tester.getSize(find.byType(IdentityCard)).height, greaterThanOrEqualTo(RoomProfileIdentityView.cardSize.height));
    expect(RoomProfileIdentityView.cardSize.title, isFalse);
    expect(find.text('CP card heading'), findsNothing);
  });

  testWidgets('the sheet hands the medals and the couple of the real bloc answer to the block', (tester) async {
    final bloc = FetchExtraDataBloc(_Extra());
    addTearDown(bloc.close);
    await tester.pumpWidget(_app(RoomProfileIdentity(user: _full, bloc: bloc), TextDirection.ltr));
    await tester.pump();
    expect(tester.getSize(find.byType(IdentityStrip)).height, 0);
    expect(tester.getSize(find.byType(IdentityCard)).height, 0);
    bloc.add(FetchExtraDataProfile(userId: '7'));
    await tester.pump();
    await tester.pump();
    expect(tester.getSize(find.byType(IdentityStrip)).height, greaterThan(0));
    expect(tester.getSize(find.byType(IdentityCard)).height, greaterThanOrEqualTo(RoomProfileIdentityView.cardSize.height));
  });

  test('the subject carries the family answer as family_data, and nothing when there is none', () {
    expect(roomProfileSubject(_full, family: const {'id': 4}).extras.object('family_data'), {'id': 4});
    expect(roomProfileSubject(_full).extras.object('family_data'), isNull);
  });

  testWidgets('the family card is built from family_data the view hands the subject', (tester) async {
    _familyCard();
    await tester.pumpWidget(_app(const RoomProfileIdentityView(user: _full, family: {'id': 4, 'family_name': 'Lions'}), TextDirection.ltr));
    await tester.pump();
    expect(find.text('family:Lions'), findsOneWidget);
    await tester.pumpWidget(_app(const RoomProfileIdentityView(user: _full), TextDirection.ltr));
    await tester.pump();
    expect(find.byKey(const ValueKey('family_card')), findsNothing);
  });

  testWidgets('the family card of the real bloc answer is built from its family_data', (tester) async {
    _familyCard();
    final bloc = FetchExtraDataBloc(_ExtraFamily());
    addTearDown(bloc.close);
    await tester.pumpWidget(_app(RoomProfileIdentity(user: _full, bloc: bloc), TextDirection.ltr));
    await tester.pump();
    expect(find.byKey(const ValueKey('family_card')), findsNothing);
    bloc.add(FetchExtraDataProfile(userId: '7'));
    await tester.pump();
    await tester.pump();
    expect(find.text('family:Lions'), findsOneWidget);
  });

  for (final ar in [false, true]) {
    final lang = ar ? 'ar' : 'en';
    testWidgets('golden $lang: a user with ID, age, level, medals and the couple, and a user with nothing', (tester) async {
      tester.view.physicalSize = const Size(375, 330);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: _app(
          Column(children: [
            const RoomProfileIdentityView(user: _full, medals: ['a', 'b', 'c', 'd'], cp: {'x': 1}),
            const SizedBox(height: 24),
            const RoomProfileIdentityView(user: _bare),
          ]),
          ar ? TextDirection.rtl : TextDirection.ltr,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await expectLater(find.byKey(key), matchesGoldenFile('goldens/room_profile_identity/sheet_$lang.png'));
    });
  }
}
