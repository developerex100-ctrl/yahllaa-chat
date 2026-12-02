import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/friendship_bar.dart';

/// What the profile answers on `social.friendship`, as a stand-in (the chat imports nothing of it).
void _fill(ValueNotifier<Map<String, Object?>> relation, List<String> log) {
  Places.register(
      'social.friendship',
      PlaceEntry(id: 'social', feature: 'profile', data: {
        'relation': (String userId) => relation,
        'call': (Map<String, Object?> args) async {
          log.add('${args['op']}:${args['userId']}');
          return {'ok': true};
        },
      }));
}

void main() {
  setUp(Places.clear);
  tearDown(Places.clear);

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => const MaterialApp(home: Scaffold(body: FriendshipBar(userId: '7'))),
      ));

  testWidgets('not friends: one button "Friend request" that sends the request', (tester) async {
    final log = <String>[];
    _fill(ValueNotifier({'state': 'none'}), log);
    await pump(tester);

    await tester.tap(find.text('Friend request'));
    expect(log, ['send:7']);
  });

  testWidgets('sent: the request-sent status and a cancel; received: accept and decline; follows the state live', (tester) async {
    final log = <String>[];
    final relation = ValueNotifier<Map<String, Object?>>({'state': 'sent'});
    _fill(relation, log);
    await pump(tester);
    expect(find.text('Request sent'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    expect(log, ['cancel:7']);

    relation.value = {'state': 'received', 'requestId': 3};
    await tester.pump();
    expect(find.text('Request sent'), findsNothing);
    await tester.tap(find.text('Accept'));
    await tester.tap(find.text('Decline'));
    expect(log, ['cancel:7', 'accept:7', 'decline:7']);
  });

  testWidgets('sent: "Request sent" is a quiet label, not a disabled gradient button; accepted removes the strip', (tester) async {
    final relation = ValueNotifier<Map<String, Object?>>({'state': 'sent'});
    _fill(relation, <String>[]);
    await pump(tester);
    expect(find.ancestor(of: find.text('Request sent'), matching: find.byType(AppButton)), findsNothing);
    expect(find.byKey(const ValueKey('friendship_sent_label')), findsOneWidget);

    relation.value = {'state': 'friends'};
    await tester.pump();
    expect(find.text('Request sent'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('friends or yourself: nothing is drawn', (tester) async {
    final relation = ValueNotifier<Map<String, Object?>>({'state': 'friends'});
    _fill(relation, <String>[]);
    await pump(tester);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.text('Friend request'), findsNothing);

    relation.value = {'state': 'self'};
    await tester.pump();
    expect(find.text('Friend request'), findsNothing);
  });

  testWidgets('without the profile: no button and no error', (tester) async {
    await pump(tester);
    expect(find.text('Friend request'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
