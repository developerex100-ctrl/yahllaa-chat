import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/person_look/avatar_overlay_metrics.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';

// The frame on a room seat must be the same multiple of the photo as
// on the profile page (photo 75 -> frame box 130).
void main() {
  test('profile page ratio is 130/75', () {
    expect(AvatarOverlayMetrics.overlayFor(75), closeTo(130, 1e-9));
  });

  for (final slot in [60.0, 80.0, 100.0, 148.0]) {
    for (final scale in [1.0, 0.85]) {
      test('seat slot $slot scale $scale: frame/avatar == profile ratio', () {
        final m = SeatMetrics.forSeat(slot, scale: scale);
        expect(m.frame / m.avatar, closeTo(130 / 75, 1e-9));
        expect(m.frame / m.avatar,
            closeTo(AvatarOverlayMetrics.overlayFor(75) / 75, 1e-9));
      });
    }
  }

  test('dense modes cap the photo but keep the same frame ratio', () {
    for (final cell in [58 * 1.04, 67.0]) {
      final slot = cell > 60 && cell < 61 ? 58.0 : 67.0;
      final m = SeatMetrics.forSeat(slot, cell: cell);
      expect(m.frame / m.avatar, closeTo(130 / 75, 1e-9));
      expect(m.frame, lessThanOrEqualTo(2 * cell - slot));
      expect(m.avatar, lessThanOrEqualTo(slot * SeatMetrics.avatarRatio));
    }
  });
}
