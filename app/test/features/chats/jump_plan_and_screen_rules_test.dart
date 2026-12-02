// The two decisions of the conversation screen that need no widget: how the list moves to a far search hit (and when it gives up),
// and what a chat with myself does not offer.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show MyDataModel;
import 'package:general/src/features/messages/presentation/messages/view/chat_screen_rules.dart';
import 'package:general/src/features/messages/presentation/messages/view/jump_plan.dart';

void main() {
  final limit = JumpPlan.attemptsLimit;
  tearDown(() => JumpPlan.attemptsLimit = limit);

  JumpStep step({int index = 100, int attempt = 1, int? lo, int? hi}) => JumpPlan.next(
        index: index,
        attempt: attempt,
        pixels: 1000,
        viewport: 800,
        min: 0,
        max: 100000,
        builtLo: lo,
        builtHi: hi,
      );

  group('jump plan', () {
    test('forty tries are allowed and the forty-first tells the person it failed', () {
      expect(JumpPlan.attemptsLimit, 40);
      expect(step(attempt: 40).offset, isNotNull);
      expect(step(attempt: 41).failed, isTrue);
    });

    test('a smaller limit gives up sooner', () {
      JumpPlan.attemptsLimit = 2;
      expect(step(attempt: 2).failed, isFalse);
      expect(step(attempt: 3).failed, isTrue);
    });

    test('a message that is not in the loaded list stops the search without a message to the person', () {
      final s = step(index: -1);
      expect(s.stopped, isTrue);
      expect(s.failed, isFalse);
    });

    test('before anything is drawn the first move is a guess by index', () {
      expect(step(index: 10).offset, 1100);
    });

    test('a far message moves by the average item size of what was drawn, toward it, in both directions', () {
      // drawn 20..29 (10 items): (800 + 1200) / 10 = 200 per item; target 60 is 35.5 items from the middle (24.5)
      expect(step(index: 60, lo: 20, hi: 29).offset, closeTo(1000 + 35.5 * 200, 0.01));
      expect(step(index: 0, lo: 20, hi: 29).offset, closeTo(0, 0.01), reason: 'clamped at the top of the list');
    });

    test('a target just outside the drawn items moves past what was drawn, toward it', () {
      expect(step(index: 30, lo: 20, hi: 29).offset, 1000 + 5.5 * 200);
    });

    test('the move never leaves the list', () {
      final s = JumpPlan.next(index: 5000, attempt: 1, pixels: 90000, viewport: 800, min: 0, max: 100000, builtLo: 0, builtHi: 9);
      expect(s.offset, 100000);
    });
  });

  group('chat screen rules', () {
    setUp(() => MyDataModel.fromJson({'id': 1}));

    test('the chat with myself has no friendship bar, no block and no report', () {
      final r = ChatScreenRules.forPeer('1');
      expect(r.showFriendshipBar, isFalse);
      expect(r.showBlock, isFalse);
      expect(r.showReport(reportAvailable: true), isFalse);
    });

    test('the chat with another person has the friendship bar and block, and the report when the feature is there', () {
      final r = ChatScreenRules.forPeer('7');
      expect(r.showFriendshipBar, isTrue);
      expect(r.showBlock, isTrue);
      expect(r.showReport(reportAvailable: true), isTrue);
      expect(r.showReport(reportAvailable: false), isFalse);
    });
  });
}
