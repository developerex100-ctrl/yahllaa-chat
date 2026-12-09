import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:general/src/core/constants/end_points.dart';

/// A small gold coin, painted (the add-on ships no image).
class LuckyCoin extends StatelessWidget {
  const LuckyCoin({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CoinPainter()),
    );
  }
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFFF3A6), Color(0xFFFFC21A), Color(0xFFE08A00)],
          stops: [0, 0.6, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.14
        ..color = const Color(0xFFB86A00),
    );
    // a five-point star in the middle
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r * 0.46 : r * 0.2;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(angle), math.sin(angle)) * radius;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFFFF6C9));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A round photo of a person, from the URL the server gave. No URL, or one that fails, draws a plain disc with the first letter.
class LuckyAvatar extends StatelessWidget {
  const LuckyAvatar({
    super.key,
    required this.image,
    required this.name,
    this.size = 36,
    this.borderColor = const Color(0xFFFFD86B),
    this.borderWidth = 1.5,
  });

  final String image;
  final String name;
  final double size;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    // The server may send a bare path ("/uploads/.."), so resolve it the way every other screen does.
    final src = EndPoints.getImage(image);
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    final fallback = Container(
      color: const Color(0xFF5B3FA8),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(color: Colors.white, fontSize: size * 0.45, fontWeight: FontWeight.w700),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: ClipOval(
        child: src.isEmpty
            ? fallback
            : Image.network(
                src,
                fit: BoxFit.cover,
                width: size,
                height: size,
                errorBuilder: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}

/// Text with a dark edge, so a number stays readable over any picture.
class LuckyOutlinedText extends StatelessWidget {
  const LuckyOutlinedText(
    this.text, {
    super.key,
    required this.size,
    this.color = const Color(0xFFFFE600),
    this.edge = const Color(0xFF7A3B00),
    this.edgeWidth = 3,
    this.italic = false,
  });

  final String text;
  final double size;
  final Color color;
  final Color edge;
  final double edgeWidth;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      height: 1,
      letterSpacing: 0.5,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = edgeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = edge,
          ),
        ),
        Text(text, maxLines: 1, softWrap: false, style: base.copyWith(color: color)),
      ],
    );
  }
}

/// The small "Pro" tag the strips carry at their corner.
class LuckyProTag extends StatelessWidget {
  const LuckyProTag({super.key, this.scale = 1});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6 * scale, vertical: 1.5 * scale),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFE5332A), Color(0xFFB3160F)]),
        borderRadius: BorderRadius.circular(10 * scale),
        border: Border.all(color: const Color(0xFFFFD86B), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LuckyCoin(size: 11 * scale),
          SizedBox(width: 2 * scale),
          Text(
            'Pro',
            style: TextStyle(
              color: const Color(0xFFFFE9A8),
              fontSize: 11 * scale,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
