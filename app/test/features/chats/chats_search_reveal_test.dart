import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/search_reveal.dart';

void main() {
  const searchKey = ValueKey('search');
  Widget app({bool keepOpen = false, VoidCallback? onRefresh}) => MaterialApp(
        home: Scaffold(
          body: SearchReveal(
            keepOpen: keepOpen,
            search: const SizedBox(key: searchKey, height: 48, child: TextField()),
            child: RefreshIndicator(
              onRefresh: () async => onRefresh?.call(),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: 60,
                itemBuilder: (_, i) => SizedBox(height: 60, child: Text('row $i')),
              ),
            ),
          ),
        ),
      );

  testWidgets('the search is hidden when the page opens', (tester) async {
    await tester.pumpWidget(app());
    expect(find.byKey(searchKey), findsNothing);
  });

  testWidgets('pulling the list down at its top shows it, and the refresh still runs', (tester) async {
    var refreshed = 0;
    await tester.pumpWidget(app(onRefresh: () => refreshed++));
    await tester.fling(find.text('row 0'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(find.byKey(searchKey), findsOneWidget);
    expect(refreshed, 1);
  });

  testWidgets('scrolling down hides it, scrolling back toward the top shows it again', (tester) async {
    await tester.pumpWidget(app());
    await tester.drag(find.text('row 0'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byKey(searchKey), findsOneWidget);

    await tester.drag(find.text('row 3'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.byKey(searchKey), findsNothing);

    await tester.drag(find.text('row 8'), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(find.byKey(searchKey), findsOneWidget);
  });

  testWidgets('it stays while it is in use', (tester) async {
    await tester.pumpWidget(app(keepOpen: true));
    expect(find.byKey(searchKey), findsOneWidget);
    await tester.drag(find.text('row 3'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.byKey(searchKey), findsOneWidget);
  });
}
