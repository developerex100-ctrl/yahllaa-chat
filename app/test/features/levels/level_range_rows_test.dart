import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/levels/domain/level_badges_entity.dart';
import 'package:general/src/features/levels/view/level_page.dart';

void main() {
  test('a range of one level is labelled with the one number, a range of many with both ends', () {
    final rows = levelRangeRows(const [
      LevelBadgesEntity(minlevel: 3, maxlevel: 3, badge: 'a.png'),
      LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: 'b.png'),
    ]);
    expect(rows.map((r) => r.label).toList(), ['3', '1-10']);
    expect(rows.map((r) => r.badge).toList(), ['a.png', 'b.png']);
  });
}
