import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';

// Owner order 12-04: the frame must sit flush on the photo, with no visible
// ring of empty space between the art and the face. The seat photo therefore
// fills 125/80 of the frame box, and the box keeps the size it always had
// (0.7 x 130/75 of the slot = 121% of it) by growing the photo to meet it.
void main() {
  test('the frame box is 125/80 of the photo', () {
    expect(SeatMetrics.frameRatio, closeTo(125 / 80, 1e-9));
  });

  for (final slot in [60.0, 80.0, 100.0, 148.0]) {
    for (final scale in [1.0, 0.85]) {
      test('seat slot $slot scale $scale: frame flush on the photo, box still 121% of the slot', () {
        final m = SeatMetrics.forSeat(slot, scale: scale);
        expect(m.frame / m.avatar, closeTo(SeatMetrics.frameRatio, 1e-9));
        expect(m.frame, closeTo(slot * 0.7 * (130 / 75), 1e-9));
      });
    }
  }

  test('dense modes cap the photo but keep the frame flush and clear of the neighbour', () {
    for (final cell in [58 * 1.04, 67.0]) {
      final slot = cell > 60 && cell < 61 ? 58.0 : 67.0;
      final m = SeatMetrics.forSeat(slot, cell: cell);
      expect(m.frame / m.avatar, closeTo(SeatMetrics.frameRatio, 1e-9));
      expect(m.frame, lessThanOrEqualTo(2 * cell - slot));
      expect(m.avatar, lessThanOrEqualTo(slot * SeatMetrics.avatarRatio));
    }
  });
}
