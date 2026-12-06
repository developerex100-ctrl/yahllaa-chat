import 'dart:async';

import 'package:flutter/material.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/lucky_gift_remote.dart';

/// The newest round already announced, so a send that pays nothing does not repeat an old win.
int _announcedRound = 0;

/// The card on screen right now, so a second win replaces it instead of stacking another one.
OverlayEntry? _openEntry;

/// Asks the server what the gift just sent paid, and puts it on screen the way the add-on does: a ball
/// with the multiplier in the middle of the room, the coins it paid under it, and a "Beri terus" button
/// that sends the same gift again without going back to the panel.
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
    required this.again,
    required this.onClose,
  });

  final double multiplier;
  final int win;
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
    _hide = Timer(const Duration(seconds: 6), () {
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
    final bottom = media.padding.bottom + 96;

    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: IgnorePointer(
        ignoring: false,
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
                  const SizedBox(height: 10),
                  _repeatButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ball() {
    return Container(
      width: 168,
      height: 168,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [Color(0xFFFFF0B8), Color(0xFFF3C43D), Color(0xFFB81FB0)],
          stops: [0.0, 0.55, 1.0],
        ),
        boxShadow: [
          BoxShadow(color: Color(0x99000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _times(widget.multiplier),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 52,
                fontWeight: FontWeight.w900,
                height: 1,
                shadows: [Shadow(color: Color(0xAA5B0B6B), blurRadius: 8)],
              ),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xCC4B0A5C),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${widget.win}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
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
