import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/typed_text_check.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show di, AppToast, ImageWidget;
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/moment_assets.dart';
import 'package:general/src/features/moment/presentation/view/component/add_moment/add_moment_screen.dart';

import 'moment_walk_content_test.dart' show openContent;
import 'moment_walk_harness.dart';

/// Owner 11-21: no forbidden word in the moments. A new moment or a comment holding one is not sent and the person is told why; a
/// comment the server refuses (422) keeps what was typed and shows the server's reason.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    AppToast.resetForTest();
    // the word filter as installed: "damn" is on the list, and the person is told
    Places.register(TypedTextCheck.place, PlaceEntry(id: 'word_filter', data: {
      'allows': (String text) {
        if (!text.contains('damn')) return true;
        AppToast.error(walkNav.currentContext, 'not allowed: damn');
        return false;
      },
    }));
  });
  tearDown(walkTearDown);

  Finder sendComment() => find.ancestor(of: find.byWidgetPredicate((w) => w is ImageWidget && w.image == MomentAssets.sendIcon), matching: find.byType(InkWell));
  String lastField(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField).last).controller!.text;

  testWidgets('a new moment with a forbidden word is not posted and tells why', (tester) async {
    di<MomentBloc>().add(const InitializeFormEvent());
    await pumpWalk(tester, const AddMomentScreen());
    await tester.enterText(find.byType(TextField).first, 'a damn moment');
    await tester.pump();
    await tester.tap(find.text('Post'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(sent.where((s) => s.method == 'POST'), isEmpty);
    expect(find.text('not allowed: damn'), findsOneWidget);
  });

  testWidgets('a comment with a forbidden word is not sent, keeps its words and tells why', (tester) async {
    await openContent(tester, authorUid: '7654321');
    await tester.enterText(find.byType(TextField).last, 'a damn comment');
    await tester.pump();
    await tester.tap(sendComment());
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/comment'), isEmpty);
    expect(lastField(tester), 'a damn comment');
    expect(find.text('not allowed: damn'), findsOneWidget);
  });

  testWidgets('a comment the server refuses keeps its words and shows the server reason, twice in a row', (tester) async {
    await openContent(tester, authorUid: '7654321');
    answers['POST /moment/5/comment'] = '{"success":false,"code":"word_filter.banned_word","message":"Your text contains a word that is not allowed.","data":null,"paginates":null}';
    for (var attempt = 1; attempt <= 2; attempt++) {
      AppToast.resetForTest();
      await tester.enterText(find.byType(TextField).last, 'a word the server knows');
      await tester.pump();
      await tester.tap(sendComment());
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/comment'), hasLength(attempt));
      expect(lastField(tester), 'a word the server knows');
      expect(find.text('Your text contains a word that is not allowed.'), findsOneWidget, reason: 'refusal $attempt is told');
    }
  });

  testWidgets('a comment the server takes empties the field', (tester) async {
    await openContent(tester, authorUid: '7654321');
    answers['POST /moment/5/comment'] = envelope(null, message: 'Success');
    await tester.enterText(find.byType(TextField).last, 'A clean comment');
    await tester.pump();
    await tester.tap(sendComment());
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(sent.where((s) => s.method == 'POST' && s.path == '/moment/5/comment'), hasLength(1));
    expect(lastField(tester), isEmpty);
  });

  testWidgets('the field reaches the filter: moment for a new moment, comment for a comment', (tester) async {
    final asked = <String>[];
    Places.clearPlace(TypedTextCheck.place);
    Places.register(TypedTextCheck.place, PlaceEntry(id: 'word_filter', data: {
      'allowsIn': (String text, {String field = 'text'}) {
        asked.add(field);
        return true;
      },
    }));
    di<MomentBloc>().add(const InitializeFormEvent());
    await pumpWalk(tester, const AddMomentScreen());
    await tester.enterText(find.byType(TextField).first, 'a moment');
    await tester.pump();
    await tester.tap(find.text('Post'));
    await settle(tester);
    expect(asked, ['moment']);
  });

  testWidgets('the comment field reaches the filter', (tester) async {
    final asked = <String>[];
    Places.clearPlace(TypedTextCheck.place);
    Places.register(TypedTextCheck.place, PlaceEntry(id: 'word_filter', data: {
      'allowsIn': (String text, {String field = 'text'}) {
        asked.add(field);
        return true;
      },
    }));
    await openContent(tester, authorUid: '7654321');
    answers['POST /moment/5/comment'] = envelope(null, message: 'Success');
    await tester.enterText(find.byType(TextField).last, 'a comment');
    await tester.pump();
    await tester.tap(sendComment());
    await settle(tester);
    expect(asked, ['comment']);
  });
}
