import 'package:flutter/material.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/lucky_gift_remote.dart';

/// The newest round already announced, so a send that pays nothing does not repeat an old win.
int _announcedRound = 0;

/// Asks the server what the gift just sent paid, and shows it once. The win was decided and paid on
/// the server; this only reports it. A round older than a few minutes belongs to another send and is
/// left alone, so the badge never shows up out of nowhere.
///
/// The badge is drawn over the room, not in a snack bar: the add-on everyone recognises puts the
/// multiplier in the middle of the screen (×5, ×50), and a bar at the bottom is easy to miss while a
/// combo is still running.
Future<void> announceLuckyWin() async {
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
    _fallbackBar(multiplier, win);
    return;
  }

  final entry = OverlayEntry(
    builder: (_) => _LuckyWinBadge(multiplier: multiplier, win: win),
  );

  overlay.insert(entry);

  // One and a half seconds to land, one second to read, then it leaves on its own.
  await Future<void>.delayed(const Duration(milliseconds: 2600));
  entry.remove();
}

/// Used only when no overlay is available (app still starting): a plain bar is better than silence.
void _fallbackBar(double multiplier, int win) {
  final context = navKey.currentContext;
  final messenger = context == null ? null : ScaffoldMessenger.maybeOf(context);
  messenger?.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 4),
      backgroundColor: const Color(0xFF7A1FA2),
      content: Text(
        'Jackpot ${_times(multiplier)}! Kamu menang $win koin',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    ),
  );
}

String _times(double multiplier) {
  final rounded = multiplier.roundToDouble();
  return (rounded - multiplier).abs() < 0.05
      ? '${rounded.toInt()}x'
      : '${multiplier.toStringAsFixed(1)}x';
}

class _LuckyWinBadge extends StatefulWidget {
  const _LuckyWinBadge({required this.multiplier, required this.win});

  final double multiplier;
  final int win;

  @override
  State<_LuckyWinBadge> createState() => _LuckyWinBadgeState();
}

class _LuckyWinBadgeState extends State<_LuckyWinBadge> {
  double _scale = 0.6;
  double _opacity = 0;

  @override
  void initState() {
    super.initState();
    // Two short steps: it pops to full size, then fades while it stays readable.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _scale = 1.08;
        _opacity = 1;
      });
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (mounted) {
          setState(() => _scale = 1);
        }
      });
      Future<void>.delayed(const Duration(milliseconds: 2100), () {
        if (mounted) {
          setState(() => _opacity = 0);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 400),
          opacity: _opacity,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            scale: _scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF5C542), Color(0xFF9B1FB8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFFFE9A3), width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'LUCKY GIFT',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _times(widget.multiplier),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 46,
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Jackpot ${widget.win} koin',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
