import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show di, ImageWidget, MyDataModel;
import 'package:general/src/features/moment/moment_assets.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_content/moment_content_screen.dart';
import 'package:general/src/features/moment/presentation/view/component/report_moment/report_moment_dialog.dart';

import 'moment_walk_harness.dart';

Map<String, Object?> comment(int id, String text) => {
      'id': id,
      'moment_id': 5,
      'user_id': 9,
      'comment': text,
      'created_at': '2026-10-30T11:00:00.000000Z',
      'updated_at': '2026-10-30T11:00:00.000000Z',
      'user': serverUser(),
    };

Map<String, Object?> like(int id) => {
      'id': id,
      'moment_id': 5,
      'user_id': 9,
      'created_at': '2026-10-30T11:00:00.000000Z',
      'updated_at': '2026-10-30T11:00:00.000000Z',
      'user': serverUser(),
    };

/// A moment screen as the feed opens it: the feed is loaded first, then the screen shows the moment at [index].
Future<MomentBloc> openContent(WidgetTester tester, {required String authorUid, int authorId = 9, bool dark = false, bool rtl = false, double scale = 1, bool pushedOverHome = false, bool noComments = false, int commentCount = 2, Map<String, dynamic> arabic = const <String, dynamic>{}}) async {
  answers['GET /moments/feed'] = feedAnswer([
    {...serverMoment(userId: authorId, comments: noComments ? 0 : commentCount, likes: noComments ? 0 : 3), 'user': serverUser(id: authorId, uid: authorUid)}
  ]);
  answers['GET /moment/5/comment'] = noComments ? <Object?>[] : [comment(1, 'Nice one'), comment(2, 'Second comment')];
  answers['GET /moment/5/like'] = noComments ? <Object?>[] : [like(1), like(2), like(3)];
  final bloc = di<MomentBloc>();
  bloc.add(const FetchMomentData());
  await settle(tester);
  final moment = bloc.state.moments.first;
  final screen = MomentContentScreen(momentId: 5, type: MomentType.popular, currentMoment: moment, currentMomentIndex: 0, momentBloc: bloc);
  await pumpWalk(tester, pushedOverHome ? const Scaffold(body: Text('home')) : screen, dark: dark, rtl: rtl, textScale: scale, arabic: arabic);
  if (pushedOverHome) {
    walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
  }
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 300));
  return bloc;
}

void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        final mode = '${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} x$scale';
        testWidgets('the moment screen $mode draws the moment, its comments and likes', (tester) async {
          await openContent(tester, authorUid: '7654321', dark: dark, rtl: rtl, scale: scale);
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Hello there'), findsOneWidget);
          expect(find.text('Nice one'), findsOneWidget);
          await shot(tester, 'content-${dark ? 'dark' : 'light'}-${rtl ? 'rtl' : 'ltr'}-x$scale');
          expect(sent.map((s) => s.toString()), containsAll(['GET /moment/5/comment?page=1', 'GET /moment/5/like?page=1']));
          await tester.tap(find.textContaining('Likes'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('a comment typed and sent is posted to the moment', (tester) async {
    await openContent(tester, authorUid: '7654321');
    answers['POST /moment/5/comment'] = envelope(null, message: 'Success');
    await tester.enterText(find.byType(TextField).last, 'A new comment');
    await tester.pump();
    await tester.tap(find.ancestor(of: find.byWidgetPredicate((w) => w is ImageWidget && w.image == MomentAssets.sendIcon), matching: find.byType(InkWell)));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final post = sent.where((s) => s.method == 'POST' && s.path == '/moment/5/comment').toList();
    expect(post, hasLength(1));
    expect((post.single.body as Map)['comment'], 'A new comment');
  });

  testWidgets('someone else\'s moment offers flag and share, not delete', (tester) async {
    await openContent(tester, authorUid: '7654321');
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    expect(find.text('Flag'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('flag opens the report page and a report with & and # in its text is sent whole', (tester) async {
    await openContent(tester, authorUid: '7654321');
    answers['POST /moment/5/report'] = envelope(null, message: 'Reported');
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flag'));
    await tester.pumpAndSettle();
    expect(find.byType(MomentReportDialog), findsOneWidget);
    // empty details: nothing is sent
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(sent.where((s) => s.path == '/moment/5/report'), isEmpty);
    // the "enter the details" toast sits over the button: wait for it to go
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).last, 'rude & ugly #1');
    await tester.tap(find.text('Send'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    final report = sent.where((s) => s.path == '/moment/5/report').toList();
    expect(report, hasLength(1));
    expect(report.single.uri.queryParameters['description'], 'rude & ugly #1');
    expect(report.single.uri.queryParameters['type'], isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a stranger who shows my displayed uid is not the owner: no delete, by users.id', (tester) async {
    await openContent(tester, authorUid: MyDataModel.getInstance().uidText, authorId: 55);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    expect(find.text('Flag'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('the author sees delete and it deletes the moment', (tester) async {
    await openContent(tester, authorUid: '999000', authorId: MyDataModel.getInstance().id!, pushedOverHome: true);
    answers['DELETE /moment/5'] = envelope(5, message: 'Success Deleted');
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    expect(find.text('Flag'), findsNothing);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(sent.where((s) => s.method == 'DELETE' && s.path == '/moment/5'), hasLength(1));
    // the moment is gone from the lists: its page closes (it used to stay open on an error)
    expect(find.byType(MomentContentScreen), findsNothing);
    expect(find.text('home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
