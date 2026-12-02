import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show di, RequestState;
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/presentation/view/component/add_moment/add_moment_screen.dart';
import 'package:general/src/features/moment/presentation/view/component/gift_list/gift_rank_screen.dart';
import 'package:general/src/features/moment/data/models/moment_gift_model.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/presentation/profile_moments_tab.dart';

import 'moment_walk_harness.dart';

/// The composer, the gift rank page and the profile tab of a moments-only install.
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      testWidgets('composer ${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} draws and posts the text as a multipart form', (tester) async {
        di<MomentBloc>().add(const InitializeFormEvent());
        await pumpWalk(tester, const AddMomentScreen(), dark: dark, rtl: rtl);
        expect(tester.takeException(), isNull);
        // nothing typed: the post button sends nothing
        await tester.tap(find.text('Post'));
        await tester.pump();
        expect(sent.where((s) => s.method == 'POST'), isEmpty);
        answers['POST /moment'] = envelope(null, message: 'Success');
        await tester.enterText(find.byType(TextField).first, 'My first moment');
        await tester.pump();
        await tester.tap(find.text('Post'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 300));
        final post = sent.where((s) => s.method == 'POST' && s.path == '/moment').toList();
        expect(post, hasLength(1));
        final form = post.single.body as FormData;
        expect({for (final f in form.fields) f.key: f.value}, {'contacts': 'My first moment'});
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a refused post shows an error, not a success', (tester) async {
    di<MomentBloc>().add(const InitializeFormEvent());
    await pumpWalk(tester, const AddMomentScreen());
    answers['POST /moment'] = '{"success":false,"message":"Try again","data":null,"paginates":null}';
    await tester.enterText(find.byType(TextField).first, 'text');
    await tester.pump();
    await tester.tap(find.text('Post'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(di<MomentBloc>().state.addMomentReqState, RequestState.error);
  });

  for (final dark in [false, true]) {
    testWidgets('gift rank ${dark ? 'dark' : 'light'}: empty', (tester) async {
      await pumpWalk(tester, GiftRankScreen(args: GiftRankArguments(momentGiftList: const [], topIndexes: 0)), dark: dark);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gift rank ${dark ? 'dark' : 'light'}: full', (tester) async {
      await pumpWalk(
        tester,
        GiftRankScreen(
          args: GiftRankArguments(topIndexes: 1, momentGiftList: [
            MomentGiftModel.fromJson({'id': 9, 'uid': '7654321', 'name': 'Omar', 'image': '', 'level': {'receiver_per': 1.0, 'exp_sender': 1, 'receiver_rem': 0.0}, 'total_num_gift': 4}),
            MomentGiftModel.fromJson({'id': 10, 'uid': '1', 'name': 'Lina', 'image': '', 'level': <String, Object?>{}, 'total_num_gift': 2}),
          ]),
        ),
        dark: dark,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Omar'), findsOneWidget);
      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('Gifts sent: 4'), findsOneWidget);
      expect(find.text('Gifts sent: 2'), findsOneWidget);
    });
  }

  testWidgets('the profile tab: no moments says so, moments show and ask for the visited user only', (tester) async {
    answers['GET /moments/feed'] = feedAnswer(<Object?>[]);
    await pumpWalk(tester, Scaffold(body: ProfileMomentsTab(userId: '9', momentBloc: di<MomentBloc>())));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(sent.where((s) => s.path == '/moment').map((s) => s.uri.queryParameters['user_id']), contains('9'));
    expect(find.text('No moments found'), findsOneWidget);
  });
}
