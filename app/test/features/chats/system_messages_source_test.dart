import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/layout/notifications/system_messages_source.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/ui/app_button.dart';
import 'package:general/src/features/layout/notifications/notification_screen.dart';

class _Fake implements SystemMessagesSource {
  final notifier = ValueNotifier(const SystemMessagesSnapshot());
  int loads = 0;
  int moreLoads = 0;
  bool lastShowLoading = true;
  bool shown = true;

  @override
  ValueListenable<SystemMessagesSnapshot> get snapshot => notifier;
  @override
  bool get isLoaded => notifier.value.state == RequestState.loaded;
  @override
  void load({bool showLoading = true}) {
    loads++;
    lastShowLoading = showLoading;
  }
  @override
  void loadMore() => moreLoads++;
  @override
  Future<void> markOpened(int id) async {}
  @override
  Future<void> markAllRead() async {}
  @override
  Future<SystemMessageLine?> lineOf(int id) async => null;
}

void main() {
  tearDown(SystemMessagesSources.clear);

  test('no chats: an empty list that never loads', () {
    expect(SystemMessagesSources.available, isFalse);
    final s = SystemMessagesSources.current;
    expect(s.snapshot.value.lines, isEmpty);
    expect(s.snapshot.value.state, RequestState.empty);
    s.load();
    s.loadMore();
  });

  test('provide replaces; clear goes back to none', () {
    final a = _Fake();
    SystemMessagesSources.provide(a);
    expect(SystemMessagesSources.current, same(a));
    final b = _Fake();
    SystemMessagesSources.provide(b);
    expect(SystemMessagesSources.current, same(b));
    SystemMessagesSources.clear();
    expect(SystemMessagesSources.available, isFalse);
  });

  test('snapshots with the same lines are equal (the page rebuilds only on change)', () {
    const line = SystemMessageLine(title: 't', created: 'c', img: 'i', fromUserId: 1);
    expect(const SystemMessagesSnapshot(state: RequestState.loaded, lines: [line]),
        const SystemMessagesSnapshot(state: RequestState.loaded, lines: [line]));
  });

  testWidgets('the notifications page asks the source to load and draws its lines',
      (tester) async {
    final src = _Fake();
    SystemMessagesSources.provide(src);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: NotificationScreen()),
    ));
    expect(src.loads, 1);
    src.notifier.value = const SystemMessagesSnapshot(
      state: RequestState.loaded,
      lines: [SystemMessageLine(title: 'Welcome gift', created: '2026-10-12', img: '', fromUserId: 1)],
    );
    await tester.pump();
    expect(find.textContaining('Welcome gift'), findsOneWidget);
  });

  testWidgets('reaching the end of the list asks for the next page', (tester) async {
    final src = _Fake();
    SystemMessagesSources.provide(src);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: NotificationScreen()),
    ));
    src.notifier.value = SystemMessagesSnapshot(
      state: RequestState.loaded,
      lines: [
        for (var i = 0; i < 40; i++)
          SystemMessageLine(title: 'm$i', created: '2026-10-12', img: '', fromUserId: 1),
      ],
    );
    await tester.pump();
    expect(src.moreLoads, 0);
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pump();
    expect(src.moreLoads, greaterThan(0));
  });

  testWidgets('the retry button reloads under the page, without the spinner', (tester) async {
    final src = _Fake();
    SystemMessagesSources.provide(src);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: NotificationScreen()),
    ));
    expect(src.loads, 1);
    src.notifier.value = const SystemMessagesSnapshot(state: RequestState.error);
    await tester.pump();
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    expect(src.loads, 2);
    expect(src.lastShowLoading, isFalse);
  });
}
