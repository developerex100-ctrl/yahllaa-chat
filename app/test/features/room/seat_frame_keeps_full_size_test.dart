import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/person_look/avatar_overlay_metrics.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';

// The seat frame is wider than the seat box (dense modes cap the
// photo, the frame stays 130/75 of it). A plain Stack child was clamped to the
// box, so the ring came out smaller than the photo.
Future<Size> _frameSize(WidgetTester tester, double box, double frame) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: box,
          height: box,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              SeatFrameBox(
                boxWidth: box,
                boxHeight: box,
                frame: frame,
                // Sizeless art, like an SVGA/Image that takes what it gets.
                child: const SizedBox.expand(key: Key('art')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return tester.getSize(find.byKey(const Key('art')));
}

void main() {
  for (final entry
      in {
        'mode 8 (cell 1.04 slot)': (100.0, 1.04),
        'mode 9 (cell = slot)': (100.0, 1.0),
        'free mode (no cap)': (100.0, null),
      }.entries) {
    testWidgets('${entry.key}: frame keeps m.frame and stays centred', (
      tester,
    ) async {
      final slot = entry.value.$1;
      final cell = entry.value.$2;
      final m = SeatMetrics.forSeat(
        slot,
        cell: cell == null ? null : slot * cell,
      );
      final size = await _frameSize(tester, slot, m.frame);
      expect(size.width, closeTo(m.frame, 1e-6));
      expect(size.height, closeTo(m.frame, 1e-6));
      expect(size.width / m.avatar, closeTo(AvatarOverlayMetrics.ratio, 1e-6));
      final art = tester.getCenter(find.byKey(const Key('art')));
      final box = tester.getCenter(find.byType(SizedBox).at(1));
      expect(art.dx, closeTo(box.dx, 1e-6));
      expect(art.dy, closeTo(box.dy, 1e-6));
    });
  }

  test('the dense modes really do need a frame wider than the box', () {
    final m = SeatMetrics.forSeat(100, cell: 104);
    expect(m.frame, greaterThan(100));
  });
}
