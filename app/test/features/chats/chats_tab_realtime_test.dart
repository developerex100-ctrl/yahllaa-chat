import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_button.dart';
import 'package:general/src/core/ui/app_empty_state.dart';
import 'package:general/src/core/ui/app_loading.dart';
import 'package:general/src/features/chats/presentation/chats_nav_tab.dart';
import 'package:general/src/features/chats/presentation/chats_unavailable_page.dart';

void main() {
  late ValueNotifier<bool?> ready;
  late ValueNotifier<bool> exhausted;
  late int retries;

  setUp(() {
    ready = ValueNotifier<bool?>(null);
    retries = 0;
    exhausted = ValueNotifier<bool>(false);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: ChatsTabGate(
            ready: ready,
            exhausted: exhausted,
            retry: () {
              retries++;
              exhausted.value = false;
            },
            chatBuilder: (_) => const Text('the chat'),
          ),
        ),
      ));

  testWidgets('unknown shows loading, then true turns into the chat', (tester) async {
    await pump(tester);
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.text('the chat'), findsNothing);
    ready.value = true;
    await tester.pump();
    expect(find.text('the chat'), findsOneWidget);
    expect(find.byType(AppLoading), findsNothing);
  });

  testWidgets('false shows the unavailable page, never the chat', (tester) async {
    ready.value = false;
    await pump(tester);
    expect(find.byType(ChatsUnavailablePage), findsOneWidget);
    expect(find.text('the chat'), findsNothing);
  });

  testWidgets('false then true: the page swaps to the chat', (tester) async {
    ready.value = false;
    await pump(tester);
    ready.value = true;
    await tester.pump();
    expect(find.byType(ChatsUnavailablePage), findsNothing);
    expect(find.text('the chat'), findsOneWidget);
  });

  testWidgets('unknown and the fetcher gave up: an error with a retry, no endless loading', (tester) async {
    await pump(tester);
    exhausted.value = true;
    await tester.pump();
    expect(find.byType(AppLoading), findsNothing);
    expect(find.byType(AppEmptyState), findsOneWidget);
    expect(find.byType(AppButton), findsOneWidget);
  });

  testWidgets('retry goes back to loading, calls the fetcher, and gives up again', (tester) async {
    await pump(tester);
    exhausted.value = true;
    await tester.pump();
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    expect(retries, 1);
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(AppEmptyState), findsNothing);
    exhausted.value = true;
    await tester.pump();
    expect(find.byType(AppEmptyState), findsOneWidget);
  });

  testWidgets('an answer after the error turns the page into the chat', (tester) async {
    await pump(tester);
    exhausted.value = true;
    await tester.pump();
    ready.value = true;
    await tester.pump();
    expect(find.text('the chat'), findsOneWidget);
  });
}
