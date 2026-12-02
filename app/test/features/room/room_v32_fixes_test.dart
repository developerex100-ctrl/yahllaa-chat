import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_toast.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/features/room/presentation/component/room_header/owner_room/owner_room.dart';

/// v32 (Dina's shots): the room's error toast started under the clock, and the room name in the header lost its start.
void main() {
  Widget app(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
      );

  group('the toast keeps clear of the status bar (1)', () {
    testWidgets('inside a subtree that removed the top padding it still starts below the real inset, with 12 at the sides', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 47);
      addTearDown(tester.view.reset);

      late BuildContext inner;
      await tester.pumpWidget(app(
        Builder(
          builder: (outer) => MediaQuery.removePadding(
            context: outer,
            removeTop: true,
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (context) {
                  inner = context;
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      ));
      expect(MediaQuery.paddingOf(inner).top, 0, reason: 'the shape of the defect: the subtree passes down no top padding');

      AppToast.error(inner, 'This needs the audio connection');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final card = tester.widgetList<Positioned>(find.byType(Positioned)).firstWhere((p) => p.top != null && p.right != null && p.left != null);
      expect(card.top, greaterThanOrEqualTo(47 + 8), reason: 'under the clock otherwise');
      expect(card.left, AppSpace.md.w);
      expect(card.right, AppSpace.md.w);
      AppToast.resetForTest();
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('the room name in the header (2)', () {
    Widget name(String text, TextDirection ambient) => ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: Directionality(
              textDirection: ambient,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(width: 85, child: RoomHeaderName(text, style: const TextStyle(fontSize: 12))),
                ),
              ),
            ),
          ),
        );

    testWidgets('a Latin name in an Arabic app reads left to right and keeps its start, the dots at its end', (tester) async {
      await tester.pumpWidget(name('dina-qa-room-v31 long long', TextDirection.rtl));

      final text = tester.widget<Text>(find.byKey(const ValueKey('room_header_name')));
      expect(text.textDirection, TextDirection.ltr);
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
      final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const ValueKey('room_header_name')), matching: find.byType(RichText)));
      expect(paragraph.getPositionForOffset(const Offset(1, 5)).offset, 0, reason: 'the left edge is the first letter');
    });

    testWidgets('an Arabic name reads right to left and keeps its start on the right', (tester) async {
      await tester.pumpWidget(name('غرفة دينا الطويلة جدا جدا جدا', TextDirection.ltr));

      final text = tester.widget<Text>(find.byKey(const ValueKey('room_header_name')));
      expect(text.textDirection, TextDirection.rtl);
      final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const ValueKey('room_header_name')), matching: find.byType(RichText)));
      final right = paragraph.size.width - 1;
      expect(paragraph.getPositionForOffset(Offset(right, 5)).offset, 0, reason: 'the right edge is the first letter');
    });
  });
}
