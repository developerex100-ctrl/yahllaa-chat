import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/chats/chat_report.dart';

final List<Map<String, Object?>> _asked = [];

/// What the profile answers on `user.block` (the shape its social places give).
PlaceEntry _blockEntry({Map<String, Object?>? answer}) => PlaceEntry(
      id: 'social',
      feature: 'profile',
      data: {
        'call': (Map<String, Object?> args) async {
          _asked.add(args);
          return answer ?? {'ok': true, 'blocked': true, 'message': 'blocked'};
        },
      },
    );

void main() {
  setUp(() {
    Places.clear();
    Places.register(userBlockPlace, _blockEntry());
  });
  tearDown(Places.clear);

  final calls = <String>[];
  ChatReportFlow flow({ChatReportAnswer? report, ChatBlockResult? block}) {
    calls.clear();
    return ChatReportFlow(
      sendReport: (room, user) async {
        calls.add('report:$room:$user');
        return report ?? const ChatReportAnswer.ok();
      },
      blockPeer: (user) async {
        calls.add('block:$user');
        return block ?? const ChatBlockResult.done('ok');
      },
    );
  }

  test('a report alone does not block', () async {
    final out = await flow().run(chatRoomId: 5, userId: 9, alsoBlock: false);
    expect(out.result, ChatReportResult.sent);
    expect(calls, ['report:5:9']);
  });

  test('a ticked box reports first, then blocks', () async {
    final out = await flow().run(chatRoomId: 5, userId: 9, alsoBlock: true);
    expect(out.result, ChatReportResult.sentAndBlocked);
    expect(calls, ['report:5:9', 'block:9']);
  });

  test('a 409 says the person was reported before and never blocks', () async {
    final out = await flow(report: const ChatReportAnswer.alreadyReported()).run(chatRoomId: 5, userId: 9, alsoBlock: true);
    expect(out.result, ChatReportResult.alreadyReported);
    expect(calls, ['report:5:9']);
  });

  test('a failed report says the report failed and does not block', () async {
    final out = await flow(report: const ChatReportAnswer.failed('boom')).run(chatRoomId: 5, userId: 9, alsoBlock: true);
    expect(out.result, ChatReportResult.reportFailed);
    expect(out.message, contains('boom'));
    expect(calls, ['report:5:9']);
  });

  test('a failed block says the report was sent and the block failed', () async {
    final out = await flow(block: const ChatBlockResult.failed('no')).run(chatRoomId: 5, userId: 9, alsoBlock: true);
    expect(out.result, ChatReportResult.sentButBlockFailed);
    expect(out.message, contains('no'));
  });

  test('without a profile installed the block is not offered and not called', () async {
    Places.clear();
    expect(ChatReportFlow.canOfferBlock, isFalse);
    final out = await flow().run(chatRoomId: 5, userId: 9, alsoBlock: true);
    expect(out.result, ChatReportResult.sent);
    expect(calls, ['report:5:9']);
  });

  test('the block goes through the user.block place of the profile, op block', () async {
    _asked.clear();
    final out = await blockPeerAfterReport('9');
    expect(out.error, isNull);
    expect(_asked.single, {'op': 'block', 'userId': '9'});
  });

  test('a refused block carries the profile error', () async {
    Places.clear();
    Places.register(userBlockPlace, _blockEntry(answer: {'ok': false, 'error': 'nope'}));
    final out = await blockPeerAfterReport('9');
    expect(out.error, 'nope');
  });

  testWidgets('the block question of a conversation goes to the profile as op confirm with the screen flag', (tester) async {
    _asked.clear();
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    await askToBlockPeer(ctx, '9', leaveScreen: false);
    expect(_asked.single['op'], 'confirm');
    expect(_asked.single['userId'], '9');
    expect(_asked.single['leaveScreen'], false);
    expect(canBlockPeer, isTrue);
    Places.clear();
    expect(canBlockPeer, isFalse);
  });

  group('the report window', () {
    Future<void> open(WidgetTester tester, List<String> calls) async {
      final flow = ChatReportFlow(
        sendReport: (room, user) async {
          calls.add('report:$room:$user');
          return const ChatReportAnswer.ok();
        },
        blockPeer: (user) async {
          calls.add('block:$user');
          return const ChatBlockResult.done('ok');
        },
      );
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showChatReportDialog(context, chatRoomId: 5, userId: 9, name: 'Sara', flow: flow),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    testWidgets('with the profile the box "Block Sara" is there, and a ticked box reports then blocks', (tester) async {
      final calls = <String>[];
      await open(tester, calls);
      expect(find.byKey(const ValueKey('confirm_checkbox')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm_checkbox')));
      await tester.pump();
      await tester.tap(find.text('Report').last);
      await tester.pumpAndSettle();
      expect(calls, ['report:5:9', 'block:9']);
    });

    testWidgets('an unticked box reports and does not block', (tester) async {
      final calls = <String>[];
      await open(tester, calls);
      await tester.tap(find.text('Report').last);
      await tester.pumpAndSettle();
      expect(calls, ['report:5:9']);
    });

    testWidgets('without the profile there is no box at all and the report goes alone', (tester) async {
      Places.clear();
      final calls = <String>[];
      await open(tester, calls);
      expect(find.byKey(const ValueKey('confirm_checkbox')), findsNothing);
      await tester.tap(find.text('Report').last);
      await tester.pumpAndSettle();
      expect(calls, ['report:5:9']);
    });

    testWidgets('cancel sends nothing', (tester) async {
      final calls = <String>[];
      await open(tester, calls);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    });
  });
}
