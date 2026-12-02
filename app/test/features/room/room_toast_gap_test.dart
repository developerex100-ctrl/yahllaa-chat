import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_button.dart';
import 'package:general/src/core/ui/app_toast.dart';

/// v33 (Khaled): the room's toast started about 30 dp under the status bar and stood taller than its text. It starts at exactly the status
/// bar's inset + 8 whatever starts the overlay it is drawn in, is as tall as its text (56 dp one line, 72 two) on any screen height, goes by itself
/// after four seconds and has a 48 dp close area.
void main() {
  /// A screen whose nested navigator starts 30 dp below the top (a header above it) and whose subtree removed the top padding, like the room.
  Future<BuildContext> room(WidgetTester tester, {Size size = const Size(375, 812)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47);
    addTearDown(tester.view.reset);
    AppToast.resetForTest();
    addTearDown(AppToast.resetForTest);

    late BuildContext inner;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (outer) => MediaQuery.removePadding(
              context: outer,
              removeTop: true,
              child: Column(
                children: [
                  const SizedBox(height: 30),
                  Expanded(
                    child: Navigator(
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (context) {
                          inner = context;
                          return const SizedBox();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    return inner;
  }

  Finder card() => find.byKey(const ValueKey('app_toast_card'));

  testWidgets('the card starts at the status bar inset + 8 on the screen, in an overlay that starts 30 dp lower', (tester) async {
    final inner = await room(tester);

    AppToast.error(inner, 'This needs the audio connection');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.getTopLeft(card()).dy, closeTo(47 + 8, 0.5));
  });

  testWidgets('one line is 56 dp and two lines are 72, on a tall screen too', (tester) async {
    final inner = await room(tester, size: const Size(375, 1000));

    AppToast.error(inner, 'Short');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getSize(card()).height, 56);

    AppToast.resetForTest();
    await tester.pump();
    AppToast.error(inner, 'A message that is long enough to take two full lines of the card and then some more words to be sure of it, '
        'a message that is long enough to take two full lines of the card and then some more words to be sure of it');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getSize(card()).height, 72);
  });

  testWidgets('the toast goes by itself after four seconds', (tester) async {
    final inner = await room(tester);

    AppToast.error(inner, 'Goes away');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 3000));
    expect(card(), findsOneWidget, reason: 'still there before the four seconds');

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(card(), findsNothing);
  });

  testWidgets('the close button has a 48 dp area', (tester) async {
    final inner = await room(tester);

    AppToast.error(inner, 'Close me');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final size = tester.getSize(find.descendant(of: card(), matching: find.byType(AppIconButton)));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
