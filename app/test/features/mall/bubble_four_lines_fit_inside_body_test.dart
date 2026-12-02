// app#144 (reopened): a 98-character message wraps to four lines and its first
// and last line sat outside the bubble on the demo. The real server art (164x132,
// copied from the demo's `show_img` for "Trial 01" and a gold VIP bubble) has
// ornaments (badge, crown, wings, glow) that stick out of the solid body; the
// painted bounds include them, so a 20/15 text padding put the first and last
// lines on the ornaments. The frame must add that band to the padding.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/presentation/component/nine_patch_bubble.dart';

void main() {
  const arts = {
    'test/features/mall/fixtures/bubbles/trial01_164x132.png': (7.0, 12.0),
    'test/features/mall/fixtures/bubbles/vip_gold_164x132.png': (18.0, 15.0),
  };
  const message =
      'This is a long chat message of ninety eight characters to wrap onto four '
      'lines inside a bubble!!!!!!!';

  setUp(BubbleArtLoader.clearForTest);

  for (final entry in arts.entries) {
    testWidgets('four lines stay inside the body of ${entry.key}',
        (tester) async {
      final path = File(entry.key).absolute.path;
      final art = (await tester.runAsync(() => BubbleArtLoader.load(path)))!;
      expect(art.bodyInsetTop, entry.value.$1, reason: 'measured from the art');
      expect(art.bodyInsetBottom, entry.value.$2);

      final frameKey = GlobalKey();
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: NinePatchBubbleFrame(
              key: frameKey,
              filePath: path,
              fallback: (_) => const SizedBox(),
              child: const Padding(
                padding: EdgeInsets.fromLTRB(15, 20, 15, 15),
                child: Text(message, key: ValueKey('t'), style: TextStyle(fontSize: 13)),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      final bubble = tester.getRect(find.byType(NinePatchBubble));
      final text = tester.getRect(find.byKey(const ValueKey('t')));
      expect(text.height, greaterThan(50), reason: 'wrapped to several lines');
      // The text sits clear of the ornament band at both ends.
      expect(text.top - bubble.top, greaterThanOrEqualTo(20 + art.bodyInsetTop));
      expect(bubble.bottom - text.bottom,
          greaterThanOrEqualTo(15 + art.bodyInsetBottom));
    });
  }
}
