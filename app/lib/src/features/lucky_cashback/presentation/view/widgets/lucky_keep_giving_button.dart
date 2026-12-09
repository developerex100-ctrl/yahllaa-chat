import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_config.dart';
import 'package:general/src/features/lucky_cashback/lucky_cashback_strings.dart';
import 'package:general/src/features/lucky_cashback/presentation/lucky_cashback_controller.dart';

/// The round "keep giving" button of a lucky combo. Every tap sends the gift again; the ring around it drains over the combo
/// length from the last tap, and when it is empty the combo is over (the controller ends it, not this button).
class LuckyKeepGivingButton extends StatefulWidget {
  const LuckyKeepGivingButton({
    super.key,
    required this.controller,
    this.size = 112,
    this.colors = const [Color(0xFFFF5BA8), Color(0xFFFF2D7A)],
  });

  final LuckyCashbackController controller;
  final double size;
  final List<Color> colors;

  @override
  State<LuckyKeepGivingButton> createState() => _LuckyKeepGivingButtonState();
}

class _LuckyKeepGivingButtonState extends State<LuckyKeepGivingButton> with TickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(vsync: this, duration: LuckyCashbackConfig.comboSession);
  late final AnimationController _press =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 120), lowerBound: 0.9, upperBound: 1, value: 1);

  @override
  void initState() {
    super.initState();
    widget.controller.comboTick.addListener(_onTick);
    _restartRing();
  }

  @override
  void dispose() {
    widget.controller.comboTick.removeListener(_onTick);
    _ring.dispose();
    _press.dispose();
    super.dispose();
  }

  int _taps = 0;

  void _onTick() {
    if (!mounted) return;
    // only a tap fills the ring again; a send going out does not
    if (widget.controller.comboTaps != _taps) _restartRing();
    setState(() {});
  }

  void _restartRing() {
    _taps = widget.controller.comboTaps;
    _ring.duration = LuckyCashbackConfig.comboSession;
    _ring.forward(from: 0);
  }

  void _tap() {
    if (!widget.controller.tap()) return;
    _press.forward(from: 0.9);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final colors = widget.colors.length >= 2 ? widget.colors : const [Color(0xFFFF5BA8), Color(0xFFFF2D7A)];
    return Semantics(
      button: true,
      label: LuckyCashbackStrings.of('keep_giving'),
      child: GestureDetector(
        onTap: _tap,
        behavior: HitTestBehavior.opaque,
        child: ScaleTransition(
          scale: _press,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [colors.first, colors.last]),
                    boxShadow: [BoxShadow(color: colors.last.withAlpha(120), blurRadius: 18, spreadRadius: 2)],
                  ),
                ),
                AnimatedBuilder(
                  animation: _ring,
                  builder: (_, __) => CustomPaint(size: Size.square(size * 0.84), painter: _RingPainter(left: 1 - _ring.value)),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: size * 0.16),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          LuckyCashbackStrings.of('keep_giving'),
                          maxLines: 1,
                          style: TextStyle(color: Colors.white, fontSize: size * 0.17, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (widget.controller.comboTaps > 1)
                      Text(
                        'x${widget.controller.comboTaps}',
                        style: TextStyle(color: const Color(0xFFFFF3A6), fontSize: size * 0.14, fontWeight: FontWeight.w900, height: 1.1),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.left});

  /// 1 = full, 0 = empty.
  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0x55FFFFFF);
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * left.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.left != left;
}
