import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_config.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_outcome.dart';
import 'package:general/src/features/lucky_cashback/lucky_cashback_strings.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_parts.dart';
import 'package:general/src/features/animated_media/widgets/show_svga.dart';

/// The colours of a win, by how grand it is: blue for the small multipliers, purple in the middle, red and gold at the top.
class LuckyOrbPalette {
  const LuckyOrbPalette(this.light, this.mid, this.dark, this.ribbon, this.ribbonDark);

  final Color light;
  final Color mid;
  final Color dark;
  final Color ribbon;
  final Color ribbonDark;

  static const _blue = LuckyOrbPalette(Color(0xFF6FD2FF), Color(0xFF1E6BFF), Color(0xFF0B2A9E), Color(0xFF2B6BF0), Color(0xFF123A9C));
  static const _purple = LuckyOrbPalette(Color(0xFFE2A6FF), Color(0xFF8E3BFF), Color(0xFF3D0F9E), Color(0xFF8A3CF0), Color(0xFF4A1A9C));
  static const _red = LuckyOrbPalette(Color(0xFFFFC08A), Color(0xFFFF3B3B), Color(0xFF8E0B1E), Color(0xFFE5332A), Color(0xFF8E120C));

  static LuckyOrbPalette of(int multiplier) {
    final g = LuckyCashbackConfig.grandeur(multiplier);
    if (g >= 0.7) return _red;
    if (g >= 0.35) return _purple;
    return _blue;
  }
}

/// The SVGA clip drawn for a multiplier, bundled in the app. A multiplier with no clip of its own (x3 and x200 today)
/// keeps the drawn ball, so a missing file never leaves the win screen empty.
class LuckyMultiplierSvga {
  const LuckyMultiplierSvga._();

  static const Map<int, String> _clips = {
    5: 'lib/src/features/lucky_cashback/assets/svga/multiple5.svga',
    10: 'lib/src/features/lucky_cashback/assets/svga/multiple10.svga',
    20: 'lib/src/features/lucky_cashback/assets/svga/multiple20.svga',
    50: 'lib/src/features/lucky_cashback/assets/svga/multiple50.svga',
    100: 'lib/src/features/lucky_cashback/assets/svga/multiple100.svga',
    250: 'lib/src/features/lucky_cashback/assets/svga/multiple250.svga',
    500: 'lib/src/features/lucky_cashback/assets/svga/multiple500.svga',
    1000: 'lib/src/features/lucky_cashback/assets/svga/multiple1000.svga',
  };

  /// The clip for this multiplier, or null when it has none and the ball is drawn instead.
  static String? of(int multiplier) => _clips[multiplier];
}

/// The picture of a multiplier win: a glowing ball with the multiplier on it ("x5"), a ribbon across it with the winner's photo
/// and the coins won, rays turning behind and sparks flying out.
///
/// It plays once (pops in, holds while the coins count up, fades out) and calls [onDone]; the caller then shows the next win. Give
/// it a new key per round so each win gets a fresh animation.
class LuckyWinOrb extends StatefulWidget {
  const LuckyWinOrb({
    super.key,
    required this.outcome,
    required this.onDone,
    this.duration = const Duration(milliseconds: 2800),
  });

  final LuckyCashbackOutcome outcome;
  final VoidCallback onDone;
  final Duration duration;

  @override
  State<LuckyWinOrb> createState() => _LuckyWinOrbState();
}

class _LuckyWinOrbState extends State<LuckyWinOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _pop = CurvedAnimation(parent: _c, curve: const Interval(0, 0.28, curve: Curves.elasticOut));
  late final Animation<double> _count = CurvedAnimation(parent: _c, curve: const Interval(0.12, 0.6, curve: Curves.easeOutCubic));
  late final Animation<double> _fade = CurvedAnimation(parent: _c, curve: const Interval(0.86, 1, curve: Curves.easeIn));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.outcome;
    final palette = LuckyOrbPalette.of(o.multiplier);
    final width = MediaQuery.of(context).size.width;
    final grand = LuckyCashbackConfig.grandeur(o.multiplier);
    final size = math.min(width * (0.62 + 0.14 * grand), 340.0);
    final svgaClip = LuckyMultiplierSvga.of(o.multiplier);

    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final scale = 0.4 + 0.6 * _pop.value;
        final shown = (o.win * _count.value).round();
        return Opacity(
          opacity: (1 - _fade.value).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: scale,
            child: SizedBox(
              width: size * 1.35,
              height: size * 1.25,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (svgaClip == null) ...[
                    Positioned.fill(
                      child: CustomPaint(painter: _RaysPainter(turn: _c.value, color: palette.light, sparks: 10 + (grand * 14).round())),
                    ),
                    SizedBox(
                      width: size,
                      height: size,
                      child: CustomPaint(painter: _BallPainter(palette: palette, shine: _c.value)),
                    ),
                    Positioned(
                      top: size * 0.36,
                      child: LuckyOutlinedText('x${o.multiplier}', size: size * 0.26, edgeWidth: size * 0.022),
                    ),
                  ] else
                    // The animation the admin bought for this multiplier: it plays once, then the ribbon and the
                    // counting coins stay on top of it.
                    SizedBox(
                      width: size * 1.12,
                      height: size * 1.12,
                      child: ShowSVGA(
                        svgaAssetPath: svgaClip,
                        isNeedToRepeat: false,
                        fit: BoxFit.contain,
                        muted: true,
                      ),
                    ),
                  Positioned(
                    bottom: size * 0.17,
                    child: _Ribbon(
                      width: size * 1.2,
                      height: size * 0.26,
                      palette: palette,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LuckyAvatar(
                            image: o.sender.image,
                            name: o.sender.name,
                            size: size * 0.17,
                            borderWidth: size * 0.014,
                          ),
                          SizedBox(width: size * 0.028),
                          LuckyCoin(size: size * 0.105),
                          SizedBox(width: size * 0.015),
                          LuckyOutlinedText(LuckyCashbackStrings.coins(shown), size: size * 0.12, edgeWidth: size * 0.012),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BallPainter extends CustomPainter {
  _BallPainter({required this.palette, required this.shine});

  final LuckyOrbPalette palette;
  final double shine;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 * 0.86;
    final rect = Rect.fromCircle(center: c, radius: r);

    // the glow around the ball
    canvas.drawCircle(
      c,
      r * 1.14,
      Paint()
        ..color = palette.light.withAlpha(90)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.16),
    );
    // the shadow it casts, so the ball sits in the picture instead of floating flat
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(0, r * 0.95), width: r * 1.45, height: r * 0.3),
      Paint()
        ..color = palette.dark.withAlpha(110)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.1),
    );
    // the ball itself: a light spot up left, the colour through the middle, the dark side low right
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.48),
          radius: 1.2,
          colors: [
            Color.lerp(palette.light, Colors.white, 0.42)!,
            palette.light,
            palette.mid,
            palette.dark,
          ],
          stops: const [0, 0.3, 0.66, 1],
        ).createShader(rect),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(rect));

    // the gold swirl on its right side
    final swirl = Path()
      ..moveTo(c.dx + r * 0.25, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 1.25, c.dy - r * 0.1, c.dx + r * 0.1, c.dy + r)
      ..lineTo(c.dx + r, c.dy + r)
      ..lineTo(c.dx + r, c.dy - r)
      ..close();
    canvas.drawPath(
      swirl,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFD86B), Color(0xCCFFC21A), Color(0xFFE08A00)],
        ).createShader(rect),
    );
    // the side that turns away from the light
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.55, 0.62),
          radius: 1.05,
          colors: [palette.dark.withAlpha(0), palette.dark.withAlpha(170)],
          stops: const [0.5, 1],
        ).createShader(rect),
    );
    // the gloss up left and the small bounce low right: what makes it read as a sphere
    final gloss = Rect.fromCenter(center: c + Offset(-r * 0.36, -r * 0.5), width: r * 0.95, height: r * 0.55);
    canvas.drawOval(
      gloss,
      Paint()
        ..shader = RadialGradient(colors: [Colors.white.withAlpha(205), Colors.white.withAlpha(0)]).createShader(gloss),
    );
    final bounce = Rect.fromCenter(center: c + Offset(r * 0.3, r * 0.42), width: r * 0.6, height: r * 0.34);
    canvas.drawOval(
      bounce,
      Paint()
        ..shader = RadialGradient(colors: [Colors.white.withAlpha(95), Colors.white.withAlpha(0)]).createShader(bounce),
    );
    // a band of light that crosses the ball as the picture plays
    final x = c.dx - r * 1.4 + (r * 2.8) * shine;
    canvas.drawRect(
      Rect.fromLTWH(x - r * 0.18, c.dy - r, r * 0.36, r * 2),
      Paint()
        ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF)])
            .createShader(Rect.fromLTWH(x - r * 0.18, c.dy - r, r * 0.36, r * 2)),
    );
    canvas.restore();

    // a soft rim of light, brightest at the top, so nothing is drawn as a hard line
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.055
        ..shader = SweepGradient(
          startAngle: -math.pi * 0.9,
          endAngle: math.pi * 1.4,
          colors: const [Color(0xFFFFF6D0), Color(0xFFFFD86B), Color(0x00FFD86B), Color(0xFFFFF6D0)],
          stops: const [0, 0.28, 0.62, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _BallPainter old) => old.shine != shine || old.palette != palette;
}

class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.turn, required this.color, required this.sparks});

  final double turn;
  final Color color;
  final int sparks;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const rays = 14;
    final paint = Paint()
      ..shader = RadialGradient(colors: [color.withAlpha(110), color.withAlpha(0)])
          .createShader(Rect.fromCircle(center: c, radius: r));
    for (var i = 0; i < rays; i++) {
      final a = turn * math.pi * 0.6 + i * 2 * math.pi / rays;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - 0.07) * r, c.dy + math.sin(a - 0.07) * r)
        ..lineTo(c.dx + math.cos(a + 0.07) * r, c.dy + math.sin(a + 0.07) * r)
        ..close();
      canvas.drawPath(path, paint);
    }
    // sparks flying out: each has its own direction and start, the same on every frame (seeded by its index)
    final spark = Paint()..color = const Color(0xFFFFE9A8);
    for (var i = 0; i < sparks; i++) {
      final seed = math.Random(i * 7919 + 13);
      final a = seed.nextDouble() * 2 * math.pi;
      final start = seed.nextDouble() * 0.5;
      final t = ((turn - start) / 0.5).clamp(0.0, 1.0);
      if (t <= 0 || t >= 1) continue;
      final d = r * (0.45 + 0.6 * t);
      spark.color = const Color(0xFFFFE9A8).withAlpha((255 * (1 - t)).round());
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * d, 2 + 2.5 * (1 - t), spark);
    }
  }

  @override
  bool shouldRepaint(covariant _RaysPainter old) => old.turn != turn;
}

/// The ribbon across the ball: a band with two folded tails.
class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.width, required this.height, required this.palette, required this.child});

  final double width;
  final double height;
  final LuckyOrbPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height * 1.35,
      child: CustomPaint(
        painter: _RibbonPainter(palette: palette, bandHeight: height),
        child: Padding(
          padding: EdgeInsets.only(bottom: height * 0.35),
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter({required this.palette, required this.bandHeight});

  final LuckyOrbPalette palette;
  final double bandHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = bandHeight;
    final tail = w * 0.12;

    // the two tails, behind and lower than the band, each with a notch
    for (final left in [true, false]) {
      final x0 = left ? 0.0 : w;
      final dir = left ? 1.0 : -1.0;
      final path = Path()
        ..moveTo(x0, h * 0.35)
        ..lineTo(x0 + dir * tail * 1.5, h * 0.35)
        ..lineTo(x0 + dir * tail * 1.5, h * 1.35)
        ..lineTo(x0, h * 1.35)
        ..lineTo(x0 + dir * tail * 0.5, h * 0.85)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.ribbon, palette.ribbonDark],
          ).createShader(Rect.fromLTWH(0, h * 0.35, w, h)),
      );
    }
    // the band, bowed a little
    final band = Path()
      ..moveTo(tail, h * 0.08)
      ..quadraticBezierTo(w / 2, -h * 0.1, w - tail, h * 0.08)
      ..lineTo(w - tail, h)
      ..quadraticBezierTo(w / 2, h * 0.84, tail, h)
      ..close();
    // a soft shadow under the band instead of an outline
    canvas.drawPath(
      band.shift(Offset(0, h * 0.1)),
      Paint()
        ..color = palette.ribbonDark.withAlpha(120)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.22),
    );
    // the band: light at the top, deep at the bottom, nothing drawn around it
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(palette.ribbon, Colors.white, 0.38)!,
            palette.ribbon,
            palette.ribbonDark,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // the gloss along the top edge, so the band looks rounded
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withAlpha(90), Colors.white.withAlpha(0)],
          stops: const [0, 0.6],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter old) => old.palette != palette || old.bandHeight != bandHeight;
}
