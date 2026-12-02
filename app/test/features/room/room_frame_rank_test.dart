import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/core/constants/asset_manager.dart';
import 'package:general/src/features/room/presentation/room_card/room_card_svga_ring.dart';

/// THE PODIUM FRAME MUST MATCH THE PLACE IT MARKS.
///
/// [RoomCardSvgaRing] took an optional `assetPath` and fell back to
/// `RoomAssets.grid1`. Every one of its three call sites built it as
/// `const RoomCardSvgaRing()` with no path, so every framed room card wore the
/// FIRST-place frame -- second and third place included. `RoomAssets.grid2`
/// (`top2room.svga`) and `grid3` (`top3room.svga`) existed with zero callers.
///
/// The frame now follows a 1-based rank, and anything off the podium renders
/// nothing instead of guessing.
void main() {
  group('RoomCardSvgaRing.assetForRank', () {
    test('each of the first three places gets its own frame', () {
      expect(RoomCardSvgaRing.assetForPlace(1), RoomAssets.grid1);
      expect(RoomCardSvgaRing.assetForPlace(2), RoomAssets.grid2);
      expect(RoomCardSvgaRing.assetForPlace(3), RoomAssets.grid3);
    });

    test('anything off the podium wears no frame at all', () {
      expect(RoomCardSvgaRing.assetForPlace(0), isNull);
      expect(RoomCardSvgaRing.assetForPlace(4), isNull);
      expect(RoomCardSvgaRing.assetForPlace(99), isNull);
      expect(RoomCardSvgaRing.assetForPlace(-1), isNull);
      expect(RoomCardSvgaRing.assetForPlace(null), isNull);
    });

    /// The original defect in one line: had the three assets ever been
    /// compared, the shared `grid1` fallback would have been visible.
    test('the three podium assets are three different files', () {
      final assets = <String>{
        RoomAssets.grid1,
        RoomAssets.grid2,
        RoomAssets.grid3,
      };
      expect(assets, hasLength(3));
    });
  });
}
