// What a screen really shows: every text and every icon with the colour it is painted in and the colour that is behind it, the second one
// read from the pixels of the picture of the frame (not from a role), so a role that is the right one on paper but lands on a card it does
// not read on comes out as a number: the contrast ratio the owner's eyes get. Used by the contrast tests (every identity, every look) and
// by the shot tool.

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show ColorManager;

import 'wallet_walk_harness.dart' show shotKey;

/// What a text is read at: the WCAG ratio for normal text.
const double readableRatio = 4.5;

/// What an icon is read at: the WCAG ratio for a graphic.
const double iconRatio = 3.0;

String hexOf(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

class TextReading {
  const TextReading(this.text, this.ink, this.background, {this.box = Rect.zero, this.icon = false});

  /// The words, or `[picture]` for a picture tinted with one colour (an icon drawn from an image).
  final String text;

  /// The colour the text is painted in (what the widget asked for).
  final Color ink;

  /// The colour that is behind the text on the picture: the most common one in its box, the ink itself left out.
  final Color background;

  /// Where the text is on the picture, in its pixels (a person or a script can look at the same place).
  final Rect box;

  /// A glyph of the icon font, or a tinted picture: read at [iconRatio], not at [readableRatio].
  final bool icon;

  /// WCAG contrast of the ink as it shows (laid over the background when it is not opaque) against the background.
  double get contrast => ColorManager.contrastRatio(Color.alphaBlend(ink, background), background);

  /// The ratio this one has to reach.
  double get needs => icon ? iconRatio : readableRatio;

  bool get readable => contrast >= needs;

  @override
  String toString() => '"$text" ${hexOf(ink)} on ${hexOf(background)} = ${contrast.toStringAsFixed(2)} (needs ${needs.toStringAsFixed(1)})';
}

/// Every text and icon under [within] (the whole frame when null), read from [image], the picture [capture] took of the frame.
Future<List<TextReading>> readTexts(WidgetTester tester, ui.Image image, {Finder? within}) async {
  final data = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
  final rgba = data!.buffer.asUint8List();
  final frame = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final scale = image.width / frame.size.width;
  final bounds = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  final readings = <TextReading>[];

  /// [local] is a box of [node] in its own coordinates: its colour behind is read from the pixels it covers on the picture.
  void read(RenderBox node, Rect local, String text, Color ink, {required bool icon}) {
    final onFrame = MatrixUtils.transformRect(node.getTransformTo(frame), local);
    final px = Rect.fromLTRB(onFrame.left * scale, onFrame.top * scale, onFrame.right * scale, onFrame.bottom * scale).intersect(bounds);
    if (px.width < 1 || px.height < 1) return;
    final inkKey = ink.a == 1 ? ink.toARGB32() & 0xFFFFFF : -1;

    final counts = <int, int>{};
    for (var y = px.top.floor(); y < px.bottom.ceil(); y++) {
      for (var x = px.left.floor(); x < px.right.ceil(); x++) {
        final i = (y * image.width + x) * 4;
        final key = (rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2];
        if (key == inkKey) continue;
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return;
    final background = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    readings.add(TextReading(text, ink, Color(0xFF000000 | background), box: px, icon: icon));
  }

  void visit(RenderObject node) {
    if (node is RenderOffstage && node.offstage) return;
    if (node is RenderParagraph) {
      final text = node.text.toPlainText();
      final boxes = text.trim().isEmpty ? const <TextBox>[] : node.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
      if (boxes.isNotEmpty) {
        var box = boxes.first.toRect();
        for (final b in boxes.skip(1)) {
          box = box.expandToInclude(b.toRect());
        }
        final style = node.text.style;
        read(node, box, text, style?.color ?? const Color(0xFF000000), icon: style?.fontFamily == 'MaterialIcons');
      }
    } else if (node is RenderImage && node.hasSize && node.color != null && node.color!.a > 0) {
      read(node, Offset.zero & node.size, '[picture]', node.color!, icon: true);
    }
    node.visitChildren(visit);
  }

  visit(within == null ? frame : tester.renderObject(within));
  return readings;
}
