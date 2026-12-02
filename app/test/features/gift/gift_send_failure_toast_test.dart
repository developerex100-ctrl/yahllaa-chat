import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_failure_toast.dart';

/// A send that never got an answer says so and carries "Try again"; a tap on the message sends the same batch again. A refusal of the
/// server is only the message.
void main() {
  tearDown(AppToast.resetForTest);

  Future<void> show(WidgetTester tester, GiftSendFailure state) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder:
            (_, __) => MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(body: TextButton(onPressed: () => showGiftSendFailure(context, state), child: const Text('go'))),
              ),
            ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a failure with a retry shows the message and "Try again", and a tap on it retries once', (tester) async {
    var retried = 0;
    await show(tester, GiftSendFailure('No internet', retry: () => retried++));

    final toast = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('No internet') && (w.data ?? '').contains(StringManager.tryAgain.tr()));
    expect(toast, findsOneWidget);
    await tester.tap(toast);
    await tester.pump();
    expect(retried, 1);
  });

  testWidgets('a refusal of the server is the message alone, with no retry in it', (tester) async {
    await show(tester, const GiftSendFailure('Not enough coins'));

    expect(find.textContaining('Not enough coins'), findsOneWidget);
    expect(find.textContaining(StringManager.tryAgain.tr()), findsNothing);
  });
}
