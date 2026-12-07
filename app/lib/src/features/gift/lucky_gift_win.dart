import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:general/src/features/animated_media/widgets/show_svga.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/lucky_gift_remote.dart';

/// The newest round already announced, so a send that pays nothing does not repeat an old win.
int _announcedRound = 0;

/// The card on screen right now, so a second win replaces it instead of stacking another one.
OverlayEntry? _openEntry;

/// The multipliers the app carries a number clip for. These clips are the multiplier itself, not a
/// coin amount: a 10000 clip with a 10000 bet pays 10000 x 10000 coins.
const List<int> _clips = [
  10, 20, 30, 50, 66, 88, 100, 200, 300, 400, 500, 666, 888,
  1000, 2000, 3000, 4000, 6000, 8000, 9000, 10000,
];

/// Asks the server what the gift just sent paid. The multiplier stays in its ball at the top centre
/// of the room, the way it always looked; the win itself goes into a small 3:1 banner on the left with
/// the sender's photo and a "Beri terus" button that sends the same gift again.
///
/// The win was decided and paid on the server; this only reports it. A round older than a few minutes
/// belongs to another send and is left alone. [again] is the caller's own send, so the button charges
/// through the same endpoint as the panel and the balance is never touched here.
Future<void> announceLuckyWin({Future<void> Function()? again}) async {
  if (!di.isRegistered<LuckyGiftRemote>()) {
    return;
  }

  final round = await di<LuckyGiftRemote>().last();
  if (round == null) {
    return;
  }

  final id = (round['id'] as num?)?.toInt() ?? 0;
  final win = (round['win'] as num?)?.toInt() ?? 0;
  if (win < 1 || id <= _announcedRound) {
    return;
  }

  final at = DateTime.tryParse('${round['at']}')?.toLocal();
  if (at == null || DateTime.now().difference(at).inSeconds > 180) {
    return;
  }

  _announcedRound = id;

  final multiplier = (round['multiplier'] as num?)?.toDouble() ?? 1;
  final name = '${round['name'] ?? ''}'.trim();
  final avatar = '${round['avatar'] ?? ''}'.trim();

  final overlay = navKey.currentState?.overlay;
  if (overlay == null) {
    return;
  }

  _openEntry?.remove();
  _openEntry = null;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _LuckyWinCard(
      multiplier: multiplier,
      win: win,
      name: name,
      avatar: avatar,
      again: again,
      onClose: () {
        entry.remove();
        if (identical(_openEntry, entry)) {
          _openEntry = null;
        }
      },
    ),
  );

  _openEntry = entry;
  overlay.insert(entry);
}

String _times(double multiplier) {
  final rounded = multiplier.roundToDouble();
  return (rounded - multiplier).abs() < 0.05
      ? '${rounded.toInt()}x'
      : '${multiplier.toStringAsFixed(1)}x';
}

class _LuckyWinCard extends StatefulWidget {
  const _LuckyWinCard({
    required this.multiplier,
    required this.win,
    required this.name,
    required this.avatar,
    required this.again,
    required this.onClose,
  });

  final double multiplier;
  final int win;
  final String name;
  final String avatar;
  final Future<void> Function()? again;
  final VoidCallback onClose;

  @override
  State<_LuckyWinCard> createState() => _LuckyWinCardState();
}

class _LuckyWinCardState extends State<_LuckyWinCard>
    with TickerProviderStateMixin {
  Timer? _hide;
  late final AnimationController _combo;
  late final AnimationController _burst;
  int _sent = 0;
  bool _busy = false;
  double _scale = 0.7;

  @override
  void initState() {
    super.initState();
    _combo = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..addStatusListener((status) {
        // The combo window closed on its own, so the next send starts counting from one again.
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _sent = 0);
        }
      });
    // The ball pops in and bursts once when the card arrives.
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _scale = 1);
      }
    });
    _arm();
  }

  /// It leaves on its own so it never sits over the room, but every "Beri terus" buys it more time.
  void _arm() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 7), () {
      if (mounted) {
        widget.onClose();
      }
    });
  }

  @override
  void dispose() {
    _combo.dispose();
    _burst.dispose();
    _hide?.cancel();
    super.dispose();
  }

  Future<void> _again() async {
    final again = widget.again;
    if (again == null || _busy) {
      return;
    }

    setState(() => _busy = true);
    _combo
      ..reset()
      ..forward();
    _arm();

    try {
      await again();
      if (mounted) {
        setState(() => _sent++);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// The size of the sender's photo that floats over the left edge of the banner.
  static const double _photo = 76;

  /// The sender's photo in a gold ring, sitting half outside the banner like a badge. Without a photo
  /// link it falls back to the first letter of the name, so the spot is never empty.
  Widget _floatingPhoto() {
    final initial = widget.name.isEmpty
        ? '?'
        : String.fromCharCode(widget.name.runes.first).toUpperCase();

    return Container(
      width: _photo,
      height: _photo,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFD54F), width: 3),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7B1FA2), Color(0xFF311B92)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0xAA000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
          BoxShadow(color: Color(0x88FFC107), blurRadius: 12, spreadRadius: 1),
        ],
      ),
      child: ClipOval(
        child: widget.avatar.isEmpty
            ? Center(
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              )
            : Image.network(
                widget.avatar,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottom = media.padding.bottom + 170;
    // The banner is 3:1 and short: about 62% of the width, pinned to the left, so it never covers the room.
    final width = (media.size.width * 0.62).clamp(200.0, 260.0);
    final height = width / 3;

    return SizedBox.expand(
      child: Stack(
        children: [
          // The split of the win as a bunch of balloons, pinned to the top centre of the room and
          // ignored by taps so it never eats a press meant for the game underneath.
          Positioned(
            top: media.padding.top + 64,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  scale: _scale,
                  child: _topCenter(),
                ),
              ),
            ),
          ),
          _bannerAt(bottom, width, height),
        ],
      ),
    );
  }

  /// The banner itself, pinned to the left above the message bar.
  Widget _bannerAt(double bottom, double width, double height) {
    return Positioned(
      left: 8,
      bottom: bottom,
      child: Material(
        color: Colors.transparent,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutBack,
          alignment: Alignment.bottomLeft,
          scale: _scale,
          child: SizedBox(
            width: width + 56 + _photo,
            height: height + 48,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: _photo * 0.55,
                  top: 0,
                  child: _banner(width, height),
                ),
                Positioned(
                  left: 0,
                  top: (height - _photo) / 2 - 4,
                  child: _floatingPhoto(),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: _repeatButton(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The face of the ball: the multiplier plays its own number clip when the app has one, so the
  /// number is the same animated art the add-on uses. A multiplier outside the clip list falls back
  /// to plain text.
  Widget _multiplierFace(double size) {
    final value = widget.multiplier.round();

    if (_clips.contains(value)) {
      return ShowSVGA(
        svgaAssetPath:
            'lib/src/features/gift/assets/cashback/wois_gift_number_$value.svga',
        width: size,
        height: size,
        fit: BoxFit.contain,
        isNeedToRepeat: false,
        muted: true,
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: EdgeInsets.all(size * 0.18),
        child: Text(
          _times(widget.multiplier),
          style: TextStyle(
            color: const Color(0xFFFFEA00),
            fontSize: size * 0.42,
            fontWeight: FontWeight.w900,
            height: 1,
            shadows: const [
              Shadow(
                color: Colors.black87,
                offset: Offset(0, 2),
                blurRadius: 5,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A colour that says how big the win is before the numbers are read: blue for the small ones,
  /// purple and orange in the middle, red at the top.
  Color _accent(double multiplier) {
    if (multiplier >= 100) {
      return const Color(0xFFFF1744);
    }
    if (multiplier >= 25) {
      return const Color(0xFFFF9100);
    }
    if (multiplier >= 5) {
      return const Color(0xFFD500F9);
    }
    return const Color(0xFF00B0FF);
  }

  /// The size of the multiplier ball at the top centre.
  static const double _orbSize = 92;

  /// The multiplier ball, with the burst that fires once as it lands: the ball pops in, a ring and
  /// fourteen rays fly out of it and fade, the way the add-on opens a win.
  Widget _topCenter() {
    final pop = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.35, end: 1.22)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 48,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.22, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 52,
      ),
    ]).animate(_burst);

    return SizedBox(
      width: _orbSize * 2.6,
      height: _orbSize * 2.6,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _burst,
            builder: (context, _) => CustomPaint(
              size: Size.square(_orbSize * 2.6),
              painter: _BurstPainter(progress: _burst.value),
            ),
          ),
          AnimatedBuilder(
            animation: pop,
            builder: (context, child) =>
                Transform.scale(scale: pop.value, child: child),
            child: _orb(_orbSize),
          ),
        ],
      ),
    );
  }

  /// The multiplier in a round ball drawn from an SVG, so the edge stays a clean circle at any size,
  /// with a glow in the win's colour behind it.
  Widget _orb(double size) {
    final accent = _accent(widget.multiplier);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.55),
            blurRadius: size * 0.22,
            spreadRadius: size * 0.03,
          ),
          BoxShadow(
            color: const Color(0x88000000),
            blurRadius: size * 0.14,
            offset: Offset(0, size * 0.05),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SvgPicture.asset(
            'lib/src/features/gift/assets/images/lucky_ball.svg',
            width: size,
            height: size,
          ),
          _multiplierFace(size * 0.74),
        ],
      ),
    );
  }

  /// One flat 3:1 banner: the ball on the left, the label in the middle and the win in a red box on
  /// the right, like the add-on's own cashback strip.
  Widget _banner(double width, double height) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SvgPicture.asset(
            'lib/src/features/gift/assets/images/lucky_banner.svg',
            fit: BoxFit.fill,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(_photo * 0.55 + 8, 6, 8, 6),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.name.isEmpty ? 'Lucky gift' : widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'Jackpot',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 6,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFD32F2F), Color(0xFF8E0E1B)],
                      ),
                      border: Border.all(color: const Color(0x99FFD54F)),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '+${widget.win}',
                          style: const TextStyle(
                            color: Color(0xFFFFEB3B),
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The multiplier in a round ball drawn from an SVG, so the edge stays a clean circle at any size,
  /// with a glow in the win's colour behind it.
  Widget _orb(double size) {
    final accent = _accent(widget.multiplier);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.55),
            blurRadius: size * 0.22,
            spreadRadius: size * 0.03,
          ),
          BoxShadow(
            color: const Color(0x88000000),
            blurRadius: size * 0.14,
            offset: Offset(0, size * 0.05),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SvgPicture.asset(
            'lib/src/features/gift/assets/images/lucky_ball.svg',
            width: size,
            height: size,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: EdgeInsets.all(size * 0.2),
              child: Text(
                _times(widget.multiplier),
                style: TextStyle(
                  color: const Color(0xFFFFEA00),
                  fontSize: size * 0.34,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  shadows: const [
                    Shadow(
                      color: Colors.black87,
                      offset: Offset(0, 2),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// One flat 3:1 banner: the ball on the left, the label in the middle and the win in a red box on
  /// the right, like the add-on's own cashback strip.
  Widget _banner(double width, double height) {
    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.fromLTRB(_photo * 0.55 + 8, 6, 8, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2.6),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xE63B1A0A), Color(0xE6A8481A), Color(0xE63B1A0A)],
        ),
        border: Border.all(color: const Color(0xFFF5C542), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.name.isEmpty ? 'Lucky gift' : widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Jackpot',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFFFD54F),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 6,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFD32F2F), Color(0xFF8E0E1B)],
                ),
                border: Border.all(color: const Color(0x99FFD54F)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '+${widget.win}',
                    style: const TextStyle(
                      color: Color(0xFFFFEB3B),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A round combo button with a gold ring that runs down while the combo window is open, like the
  /// add-on's cashback button: every tap sends the same gift again, adds one to the combo, and
  /// restarts the ring. When the ring finishes, the count starts over at one.
  Widget _repeatButton() {
    return GestureDetector(
      onTap: _again,
      child: SizedBox(
        width: 64,
        height: 64,
        child: AnimatedBuilder(
          animation: _combo,
          builder: (context, child) {
            return CustomPaint(
              painter: _ComboRingPainter(progress: 1 - _combo.value),
              child: child,
            );
          },
          child: Center(
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFF5294), Color(0xFFE91E63)],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x8CFF4081),
                    blurRadius: 14,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _busy ? 'Kirim…' : 'Beri terus',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                    ),
                  ),
                  if (_sent > 0)
                    Text(
                      'x${_sent + 1}',
                      style: const TextStyle(
                        color: Color(0xFFFFEB3B),
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

}

/// The gold arc around the combo button: how much of the combo window is still left.
class _ComboRingPainter extends CustomPainter {
  _ComboRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 3;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..color = Colors.white24,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      6.2832 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFD54F),
    );
  }

  @override
  bool shouldRepaint(_ComboRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// The burst that fires when the multiplier ball lands: an expanding ring and a spray of rays, both
/// fading out as they travel.
class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    if (p >= 1) {
      return;
    }

    final center = size.center(Offset.zero);
    final base = size.width / 2;
    final fade = 1 - p;

    canvas.drawCircle(
      center,
      base * (0.32 + 0.5 * p),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * fade
        ..color = const Color(0xFFFFD54F).withOpacity(0.8 * fade),
    );

    final ray = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8 * fade;

    for (var i = 0; i < 14; i++) {
      final angle = (i / 14) * math.pi * 2 + 0.22;
      final dir = Offset(math.cos(angle), math.sin(angle));
      ray.color = (i.isEven ? const Color(0xFFFFEB3B) : const Color(0xFFFF8A00))
          .withOpacity(fade);
      canvas.drawLine(
        center + dir * (base * (0.3 + 0.26 * p)),
        center + dir * (base * (0.52 + 0.44 * p)),
        ray,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
