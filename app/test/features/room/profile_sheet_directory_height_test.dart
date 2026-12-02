// The small profile sheet is as tall as its data, but the identity directory answers a moment after the sheet opens (marks, badges, medals):
// the sheet must not jump when it lands, and on a small screen Gift and @ stay reachable by scrolling.
import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/identity/identity_chip.dart';
import 'package:general/src/core/widgets/identity/identity_directory.dart';
import 'package:general/src/core/widgets/identity/identity_mark_box.dart';
import 'package:general/src/core/widgets/identity/identity_slots.dart';
import 'package:general/src/features/badges/bloc/get_user_badges_bloc.dart';
import 'package:general/src/features/badges/data/user_badges_model.dart';
import 'package:general/src/features/badges/domain/badges_use_cases.dart';
import 'package:general/src/features/room/data/model/extra_profile_data_model.dart';
import 'package:general/src/features/room/domain/use_case/extra_profile_data_uc.dart';
import 'package:general/src/features/room/presentation/component/profile/bloc/extra_data_profile_bloc.dart';
import 'package:general/src/features/room/presentation/component/profile/new_profile_body.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/room_strings.dart';

class _Extra implements ExtraProfileDataUc {
  @override
  ResultFuture<BaseResponse<ExtraProfileDataModel>> call(String params) async =>
      const Right(BaseResponse(success: true, message: '', data: ExtraProfileDataModel()));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Badges implements UserBadgeUc {
  @override
  ResultFuture<BaseResponse<UserBadgesModel>> call(int params) => Completer<Either<NetworkExceptions, BaseResponse<UserBadgesModel>>>().future;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _ExtraBloc extends FetchExtraDataBloc {
  _ExtraBloc() : super(_Extra());
}

class _BadgesBloc extends GetUserBadgesBloc {
  _BadgesBloc() : super(userBadgeUc: _Badges());
}

const _user = UserInRoomModel(id: 7, name: 'Ahmed Samir', image: '', uid: '9000101', publicId: '222', gender: 2, age: 27, countryIso: 'EG');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('psdh').path));

  setUp(() async {
    IdentityDirectory.instance.reset();
    IdentityDirectory.window = const Duration(milliseconds: 10);
    identityDataSources.register(IdentityDataSource(id: 'src', order: 0, load: (ids) async => {for (final i in ids) i: <String, Object?>{'ok': true}}));
    identityMarks.register(IdentityMarkEntry(
      id: 'm',
      order: 0,
      builder: (c, s, st) => s.loaded['src'] == null ? null : [IdentityMarkBox(height: st.height, aspect: 3, child: const SizedBox(width: 10, height: 10))],
    ));
    identityTags.register(IdentityTagEntry(
      id: 't',
      order: 0,
      builder: (c, s) => s.loaded['src'] == null ? null : [Container(width: 60, height: 28, color: const Color(0xFF8B5CF6))],
    ));
    identityStrip.register(IdentityStripEntry(
      id: 'medals',
      order: 0,
      builder: (c, s) => s.loaded['src'] == null ? null : [for (var i = 0; i < 3; i++) Container(width: 32, height: 32, color: const Color(0xFFE0A100))],
    ));
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
    di.registerFactory<FetchExtraDataBloc>(() => _ExtraBloc());
    di.registerFactory<GetUserBadgesBloc>(() => _BadgesBloc());
  });
  tearDown(() async {
    identityMarks.clear();
    identityTags.clear();
    identityStrip.clear();
    identityDataSources.clear();
    Places.clear();
    IdentityDirectory.instance.reset();
    await di.reset();
  });

  Future<(double, double)> heights(WidgetTester tester, Size screen) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: NewProfileBody(roomData: EnterRoomModel(), userData: _user, isMyProfile: false, userId: '7'),
          ),
        ),
      ),
    ));
    await tester.pump();
    final before = tester.getSize(find.byType(NewProfileBody)).height;
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    final after = tester.getSize(find.byType(NewProfileBody)).height;
    return (before, after);
  }

  Future<void> open(WidgetTester tester, Size screen, {Map<String, Map<String, Object?>> Function(List<String>)? answer}) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: NewProfileBody(roomData: EnterRoomModel(), userData: _user, isMyProfile: false, userId: '7'),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  double sheet(WidgetTester tester) => tester.getSize(find.byType(NewProfileBody)).height;

  // the name's auto-scroll loop and the directory's retry timer outlive the widget: let them fire before the test ends
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  }

  Future<void> land(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
  }

  testWidgets('with data coming: the sheet keeps the room of one strip while waiting, so the jump is smaller than the whole block', (tester) async {
    await open(tester, const Size(375, 812));
    final waiting = sheet(tester);
    await land(tester);
    final landed = sheet(tester);
    expect(find.byType(IdentityMarkBox), findsOneWidget, reason: 'the answer landed');

    // without the reserve (the old behaviour) the sheet was this much shorter before the answer
    final block = IdentityTokens.runGap + IdentityTokens.tagItem + IdentityTokens.runGap + IdentityTokens.stripItem;
    expect(landed - waiting, lessThan(block), reason: 'the jump is only what the strip line did not already hold');
    expect(landed - waiting, greaterThanOrEqualTo(0));
    expect(waiting, greaterThan(0));
    await finish(tester);
  });

  testWidgets('a user the directory has nothing for gets the reserve back when the answer lands (as tall as its data)', (tester) async {
    identityDataSources.clear();
    identityDataSources.register(IdentityDataSource(id: 'src', order: 0, load: (ids) async => {}));
    await open(tester, const Size(375, 812));
    final waiting = sheet(tester);
    await land(tester);
    expect(sheet(tester), lessThan(waiting), reason: 'the reserved line is given back');
    expect(waiting - sheet(tester), closeTo((IdentityTokens.runGap + IdentityTokens.stripItem), 1.0));
    await finish(tester);
  });

  testWidgets('a failed read gives the reserve back too (it never stays as a blank gap)', (tester) async {
    identityDataSources.clear();
    identityDataSources.register(IdentityDataSource(id: 'src', order: 0, load: (ids) async => throw StateError('down')));
    final previous = FlutterError.onError;
    final reported = <String>[];
    FlutterError.onError = (d) => reported.add(d.exceptionAsString());
    await open(tester, const Size(375, 812));
    final waiting = sheet(tester);
    await land(tester);
    final after = sheet(tester);
    FlutterError.onError = previous;
    expect(reported.any((e) => e.contains('down')), isTrue, reason: 'the read failed (and was reported)');
    expect(after, lessThan(waiting));
    await finish(tester);
  });

  testWidgets('320 x 568: the sheet is capped and Gift and @ are still reached by scrolling, with the data in', (tester) async {
    await open(tester, const Size(320, 568));
    await land(tester);
    expect(sheet(tester), lessThanOrEqualTo(568 * 0.75 + 1));
    for (final title in [RoomStrings.gift.tr(), RoomStrings.taAtLabel.tr()]) {
      final button = find.text(title);
      expect(button, findsOneWidget, reason: title);
      await tester.ensureVisible(button);
      await tester.pump();
      final r = tester.getRect(button);
      final body = tester.getRect(find.byType(NewProfileBody));
      expect(r.bottom, lessThanOrEqualTo(body.bottom + 0.5), reason: '$title is inside the sheet after scrolling');
      expect(r.top, greaterThanOrEqualTo(body.top - 0.5), reason: title);
    }
    await finish(tester);
  });
}
