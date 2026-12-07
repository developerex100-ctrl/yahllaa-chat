import 'dart:async';

import 'package:flutter/material.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/lucky_gift_remote.dart';

/// The newest round already announced, so a send that pays nothing does not repeat an old win.
int _announcedRound = 0;

/// The card on screen right now, so a second win replaces it instead of stacking another one.
OverlayEntry? _openEntry;

/// Asks the server what the gift just sent paid, and shows it as one small 3:1 banner on the left of
/// the room: the multiplier in a ball, the win beside it, and a "Beri terus" button that sends the
/// same gift again.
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
  final parts = <int>[
    for (final part in (round['parts'] as List? ?? const []))
      if (part is num && part.toInt() > 0) part.toInt(),
  ];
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
      parts: parts,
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
    required this.parts,
    required this.name,
    required this.avatar,
    required this.again,
    required this.onClose,
  });

  final double multiplier;
  final int win;
  final List<int> parts;
  final String name;
  final String avatar;
  final Future<void> Function()? again;
  final VoidCallback onClose;

  @override
  State<_LuckyWinCard> createState() => _LuckyWinCardState();
}

class _LuckyWinCardState extends State<_LuckyWinCard>
    with SingleTickerProviderStateMixin {
  Timer? _hide;
  late final AnimationController _combo;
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
  static const double _photo = 62;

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
                    fontSize: 26,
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
                      fontSize: 26,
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
    // The banner is 3:1 and takes about 78% of the width, pinned to the left, so it never covers the room.
    final width = (media.size.width * 0.78).clamp(240.0, 340.0);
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
                  child: _balloons(),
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

  /// The win split into its parts, each one a gold balloon with a short string, hung in a bunch that
  /// is a little uneven so it reads as balloons rather than a row of buttons.
  Widget _balloons() {
    final values = widget.parts.isEmpty ? <int>[widget.win] : widget.parts;
    final shown = values.take(5).toList();

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < shown.length; i++)
          Padding(
            padding: EdgeInsets.only(
              left: i == 0 ? 0 : 6,
              top: i.isOdd ? 18 : 0,
            ),
            child: _balloon(shown[i]),
          ),
      ],
    );
  }

  /// One balloon: the part inside a gold ball, a short string under it.
  Widget _balloon(int value) {
    const size = 56.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              colors: [Color(0xFFFFF59D), Color(0xFFF9A825), Color(0xFF8D4E00)],
              stops: [0, 0.62, 1],
            ),
            border: Border.all(color: const Color(0xFFFFD54F), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x77000000),
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Text(
                '$value',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  shadows: [
                    Shadow(
                      color: Colors.black87,
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(width: 2, height: 14, color: const Color(0x99FFD54F)),
      ],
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

  /// The multiplier in a small glowing ball with a gold ring, so it still reads at a glance.
  Widget _orb(double size) {
    final accent = _accent(widget.multiplier);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            accent.withOpacity(0.85),
            const Color(0xFF0D47A1),
            const Color(0xFFFFD54F),
          ],
          stops: const [0.35, 0.78, 1],
        ),
        border: Border.all(color: const Color(0xFFFFD700), width: 2),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.55),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(
            _times(widget.multiplier),
            style: const TextStyle(
              color: Color(0xFFFFEA00),
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1,
              shadows: [
                Shadow(color: Colors.black87, offset: Offset(0, 2), blurRadius: 4),
              ],
            ),
          ),
        ),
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
          _orb(height - 18),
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
