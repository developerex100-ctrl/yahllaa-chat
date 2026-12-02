import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/me_looks/header_art/me_wallet_button.dart';

import '../../../support/golden_fonts.dart';

/// The wallet button of the header-art look, measured: a pill with 10 of padding on each side of its label outside the FittedBox, never narrower than 76,
/// its label never drawn under 11 sp (past that the button grows and the title gives way), and the label touching no edge, in English and in Arabic at
/// 360 and 390 dp, text scale 1.0 and 1.3. The goldens cannot judge this: they are English only.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadGoldenFonts(icons: false);
  });

  Future<void> pump(WidgetTester tester, {required double width, required double scale, required TextDirection dir, required String title, required String label}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: dir, child: c!),
        ),
        home: Scaffold(
          body: Align(
            alignment: AlignmentDirectional.topStart,
            // the strip of the header art: from a third of the screen to 15 from the edge
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: width / 3.0, end: 15.w),
              child: MeWalletRow(title: title, buttonLabel: label, onPressed: () {}, buttonColor: Colors.white, buttonLabelColor: Colors.orange),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  const cases = [
    ('View wallet', 'My Wallet', TextDirection.ltr),
    ('عرض المحفظة', 'محفظتي', TextDirection.rtl),
    // a long translation: the room runs out, the button grows and the title gives way
    ('Open my wallet page now', 'My Wallet', TextDirection.ltr),
    ('افتح صفحة محفظتي الآن', 'محفظتي', TextDirection.rtl),
  ];

  test('the numbers of the design are these, whatever the rest of the file reads from the widget', () {
    expect(MeWalletRow.minButtonWidth, 76);
    expect(MeWalletRow.innerPadding, 10);
    expect(MeWalletRow.minLabelSize, 11);
    expect(MeWalletRow.height, 35);
    expect(MeWalletRow.labelSize, 13);
  });

  for (final (label, title, dir) in cases) {
    for (final width in [360.0, 390.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('$label at $width dp x$scale: padded, a pill of 76 or more, label at 11 sp or more, no edge touched', (tester) async {
          await pump(tester, width: width, scale: scale, dir: dir, title: title, label: label);

          final button = tester.getRect(find.byKey(MeWalletRow.buttonKey));
          final text = tester.getRect(find.byKey(MeWalletRow.labelKey));
          final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(MeWalletRow.labelKey), matching: find.byType(RichText)));
          // what the FittedBox did to the label: drawn width over laid-out width, times the size the text asked for (13 sp x the text scale)
          final shrink = text.width / paragraph.size.width;
          final drawnSize = MeWalletRow.labelSize.sp * scale * shrink;

          expect(button.height, closeTo(MeWalletRow.height.h, 0.01), reason: 'height as it was');
          expect(button.width, greaterThanOrEqualTo(MeWalletRow.minButtonWidth.w - 0.01), reason: 'a pill, not a circle');
          expect(text.left - button.left, greaterThanOrEqualTo(MeWalletRow.innerPadding.w - 0.5), reason: 'label clear of the left edge');
          expect(button.right - text.right, greaterThanOrEqualTo(MeWalletRow.innerPadding.w - 0.5), reason: 'label clear of the right edge');
          expect(drawnSize, greaterThanOrEqualTo(MeWalletRow.minLabelSize.sp - 0.01), reason: 'label drawn at $drawnSize, not under 11 sp');
          // the title gave way, it did not push the button out of the strip
          final strip = Rect.fromLTRB(
            dir == TextDirection.ltr ? width / 3.0 : 15.w,
            0,
            dir == TextDirection.ltr ? width - 15.w : width - width / 3.0,
            800,
          );
          expect(button.left, greaterThanOrEqualTo(strip.left - 0.5));
          expect(button.right, lessThanOrEqualTo(strip.right + 0.5));
        });
      }
    }
  }

  test('the width rule: hug the label, give room back to the title, never under the label at 11 sp, never under 76', () {
    double w({required double room, double natural = 70, double shrunk = 59}) =>
        MeWalletRow.buttonWidth(total: room + 50, titleWidth: 42, natural: natural, shrunk: shrunk, pad: 10, min: 76, gapWidth: 8);

    expect(w(room: 300), 90, reason: 'room to spare: the label + 20');
    expect(w(room: 85), 85, reason: 'less room than the label wants: the room, the label shrinks inside');
    expect(w(room: 60), 79, reason: 'under the floor: the label at 11 sp + 20, the title gives way');
    expect(w(room: 300, natural: 40, shrunk: 33), 76, reason: 'a short label: 76');
  });
}
