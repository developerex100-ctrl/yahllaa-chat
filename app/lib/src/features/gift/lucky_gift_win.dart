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

class _LuckyWinCardState extends State<_LuckyWinCard> {
  Timer? _hide;
  int _sent = 0;
  bool _busy = false;
  double _scale = 0.7;

  @override
  void initState() {
    super.initState();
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
    _hide?.cancel();
    super.dispose();
  }

  Future<void> _again() async {
    final again = widget.again;
    if (again == null || _busy) {
      return;
    }

    setState(() => _busy = true);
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

  Widget _repeatButton() {
    final label = _busy
        ? 'Mengirim…'
        : _sent == 0
            ? 'Beri terus'
            : 'Beri terus  x${_sent + 1}';

    return GestureDetector(
      onTap: _again,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF5FA2), Color(0xFFD81B8C)],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFFFD1E6), width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 5)),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
