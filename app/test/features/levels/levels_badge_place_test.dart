import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/features/levels/view/widgets/level_badge.dart';

void main() {
  testWidgets('the levels.badge entry draws a LevelBadge from the reader values', (t) async {
    final builder = levelsBadgeEntry.get<PlaceWidgetBuilder>('builder')!;
    late Widget made;
    await t.pumpWidget(Builder(builder: (context) {
      made = builder(context, {'image': 'a.png', 'width': 10, 'height': 12.5, 'boxFit': BoxFit.fill});
      return const SizedBox();
    }));
    final badge = made as LevelBadge;
    expect(badge.image, 'a.png');
    expect(badge.width, 10.0);
    expect(badge.height, 12.5);
    expect(badge.boxFit, BoxFit.fill);
    expect(levelsBadgeEntry.id, 'levels');
  });
}
