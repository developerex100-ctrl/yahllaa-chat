// The tags (badges) the user switched on show in EVERY look of the "Me" tab, read through the identity directory like a real feature wires them:
// under the status in the grid look, above it in the classic look, under the name in the others (header_art, chips, mico).
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/profile_header_action.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';

import 'me_look_subject.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Bloc extends FetchUserDataBloc {
  _Bloc() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(
      reqState: RequestState.loaded,
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara Ahmed', 'uid': '1234567', 'bio': 'My status line'}),
    ));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    AppThemeMode.setForTest(null);
    meLookTearDown();
    Places.clear();
    profileMenuEntries.clear();
    profileHeaderActions.clear();
    identityTags.clear();
    identityDataSources.clear();
    IdentityDirectory.instance.reset();
    await GetIt.instance.reset();
  });

  // the way the badges feature is wired: one batched read, the builder reads subject.loaded
  void wire(List<String> asked) {
    identityDataSources.register(IdentityDataSource(id: 'badges', order: 0, load: (ids) async {
      asked.addAll(ids);
      return {for (final i in ids) i: {'shown': 2}};
    }));
    identityTags.register(IdentityTagEntry(
      id: 'badges',
      order: 0,
      builder: (c, s) => [for (var i = 0; i < ((s.loaded['badges']?['shown'] as int?) ?? 0); i++) SizedBox(key: ValueKey('tag_$i'), width: 28, height: 28)],
    ));
  }

  for (final look in meLooks) {
    testWidgets('$look: the tags that come from the directory show', (tester) async {
      final asked = <String>[];
      wire(asked);
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
      meLookSetUp(look);
      tester.view.physicalSize = const Size(390 * 2, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) return;
        prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: meLookPage(look)),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(find.byKey(const ValueKey('tag_0')), findsOneWidget, reason: '$look draws the tags');
      expect(find.byKey(const ValueKey('tag_1')), findsOneWidget);
      expect(asked, ['3'], reason: 'one read for the one user');
      final tag = tester.getRect(find.byKey(const ValueKey('tag_0')));
      final name = tester.getRect(find.text('Sara Ahmed').first);
      expect(tag.top, greaterThanOrEqualTo(name.bottom), reason: 'under the name');
      if (look == 'grid') {
        final bio = tester.getRect(find.text('My status line').first);
        expect(tag.top, greaterThanOrEqualTo(bio.bottom), reason: 'under the status');
      }
      if (look == 'classic') {
        // the classic look (owner 11-20): the badges under the ID and the levels, above the status
        final bio = tester.getRect(find.text('My status line').first);
        expect(tag.bottom, lessThanOrEqualTo(bio.top), reason: 'above the status');
      }
      // let the page's own timers run out before the test ends
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
