import 'dart:async';

import 'package:flutter/material.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/animated_media/widgets/show_svga.dart';
import 'package:general/src/features/gift/data/lucky_gift_remote.dart';

/// The newest round already announced, so a send that pays nothing does not repeat an old win.
int _announcedRound = 0;

/// The card on screen right now, so a second win replaces it instead of stacking another one.
OverlayEntry? _openEntry;

/// The amounts the app carries a number clip for. Copied from the add-on's own cashback set: a part
/// outside this list has no animation, and the card shows it as plain text instead.
const List<int> _clips = [
  10000, 9000, 8000, 6000, 4000, 3000, 2000, 1000, 888, 666,
  500, 400, 300, 200, 100, 88, 66, 50, 30, 20, 10,
];

/// Asks the server what the gift just sent paid, and puts it on screen the way the add-on does: the
/// multiplier in a ball, the win split into numbers under it, each number played with its own clip,
/// and a "Beri terus" button that sends the same gift again.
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
    required this.again,
    required this.onClose,
  });

  final double multiplier;
  final int win;
  final List<int> parts;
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

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottom = media.padding.bottom + 90;

    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: AnimatedScale(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutBack,
            scale: _scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ball(),
                const SizedBox(height: 8),
                _repeatButton(),
              ],
            ),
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

  /// The multiplier in a glowing ball with a gold ring, the way the add-on draws it, so a big win
  /// reads from across the room. The win itself sits underneath, one clip per number.
  Widget _orb() {
    final accent = _accent(widget.multiplier);

    return Container(
      width: 150,
      height: 150,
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
        border: Border.all(color: const Color(0xFFFFD700), width: 3.5),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.65),
            blurRadius: 28,
            spreadRadius: 6,
          ),
          const BoxShadow(
            color: Color(0x99000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Text(
        _times(widget.multiplier),
        style: const TextStyle(
          color: Color(0xFFFFEA00),
          fontSize: 44,
          fontWeight: FontWeight.w900,
          height: 1,
          shadows: [
            Shadow(color: Colors.black87, offset: Offset(0, 3), blurRadius: 8),
          ],
        ),
      ),
    );
  }

  Widget _ball() {
    final numbers = widget.parts.isEmpty ? [widget.win] : widget.parts;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _orb(),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: const Color(0xCC12061A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x66F5C542)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final value in numbers) _number(value),
              const SizedBox(height: 2),
              Text(
                'Jackpot ${widget.win} koin',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _number(int value) {
    if (_clips.contains(value)) {
      return ShowSVGA(
        svgaAssetPath:
            'lib/src/features/gift/assets/cashback/wois_gift_number_$value.svga',
        width: 190,
        height: 62,
        fit: BoxFit.contain,
        isNeedToRepeat: false,
        muted: true,
      );
    }

    // No clip for this amount (a big win's rounded share): the number itself, not a blank space.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '$value',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 30,
          fontWeight: FontWeight.w900,
        ),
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
        width: 84,
        height: 84,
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
              width: 72,
              height: 72,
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
                      fontSize: 12,
                    ),
                  ),
                  if (_sent > 0)
                    Text(
                      'x${_sent + 1}',
                      style: const TextStyle(
                        color: Color(0xFFFFEB3B),
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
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
