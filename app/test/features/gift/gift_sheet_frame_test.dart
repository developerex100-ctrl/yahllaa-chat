import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/presentation/gift_sheet_frame.dart';

/// The gifts box closes from any empty place of the screen: one tap above it or beside it, or a drag down; a tap inside it never closes it.
void main() {
  Future<void> open(WidgetTester tester, {double width = 300}) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('open'),
                  onPressed:
                      () => showGiftSheet<void>(
                        context,
                        SizedBox(
                          width: width,
                          height: 400,
                          child: Column(
                            children: [
                              ElevatedButton(key: const ValueKey('inner'), onPressed: () {}, child: const Text('inner')),
                              const SizedBox(height: 200, child: Text('gap')),
                            ],
                          ),
                        ),
                      ),
                  child: const Text('open'),
                ),
              ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsOneWidget);
  }

  testWidgets('a tap above the box closes it', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsNothing);
  });

  testWidgets('a tap beside the box (it is narrower than the screen) closes it', (tester) async {
    await open(tester, width: 200);
    await tester.tapAt(const Offset(20, 700));
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsNothing);
  });

  testWidgets('a tap inside the box does not close it: on a button, or on an empty gap of the box', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('inner')));
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsOneWidget);

    await tester.tap(find.text('gap'));
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsOneWidget);
    final box = tester.getRect(find.byKey(const ValueKey('gift_sheet_inside')));
    await tester.tapAt(Offset(box.center.dx, box.bottom - 20));
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsOneWidget, reason: 'a point of the box with nothing drawn on it');
  });

  testWidgets('a drag down closes it', (tester) async {
    await open(tester);
    await tester.fling(find.text('gap'), const Offset(0, 500), 1500);
    await tester.pumpAndSettle();
    expect(find.text('inner'), findsNothing);
  });
}
