// The frame of the small profile sheet, drawn with a coloured gradient test frame (a dark frame on the dark screen shows nothing): its ornament
// (the white bar at its very top) starts above the sheet whole, the frame keeps its size, and what is below the sheet's bottom edge is cut.
// Renew with: flutter test test/features/room/profile_frame_box_golden_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/component/profile/profile_frame_media.dart';

const _top = 70.0;
const _sheetHeight = 260.0;
const _reference = 520.0;

Widget _frame() => Container(
      key: const ValueKey('test_frame'),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF2D55), Color(0xFFFFC107), Color(0xFF00E5FF), Color(0xFF7C4DFF)])),
      child: const Align(alignment: Alignment.topCenter, child: SizedBox(height: 14, width: double.infinity, child: ColoredBox(color: Colors.white))),
    );

Widget _screen() => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF30343F),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: _sheetHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                profileFrameBox(frame: _frame(), top: _top, referenceHeight: _reference),
                const Center(child: Text('sheet', style: TextStyle(color: Colors.black, fontSize: 20))),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('the frame starts above the sheet with its top bar whole, keeps its size and is cut at the sheet bottom', (tester) async {
    tester.view.physicalSize = const Size(375, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_screen());

    final frame = tester.getRect(find.byKey(const ValueKey('test_frame')));
    final clip = tester.getRect(find.byType(ClipRect));
    final box = tester.getRect(find.byType(OverflowBox));
    final sheetBottom = tester.getRect(find.byType(SizedBox).first).bottom;

    expect(clip.top, closeTo(700 - _sheetHeight - _top, 0.5), reason: 'the clip opens above the sheet by the ornament height');
    expect(clip.bottom, closeTo(sheetBottom, 0.5), reason: 'and closes at the sheet bottom');
    expect(box.top, closeTo(clip.top, 0.5));
    expect(frame.top, closeTo(clip.top, 0.5), reason: 'the frame starts at the very top of its box');
    expect(frame.height, closeTo(_reference, 0.5), reason: 'the frame keeps its reference size');
    expect(frame.bottom, greaterThan(clip.bottom), reason: 'the part below the sheet exists and is cut');
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/profile_sheet/frame_box_gradient.png'));
  });
}
