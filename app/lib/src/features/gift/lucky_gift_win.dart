import 'package:flutter/material.dart';
import 'package:general/main.dart' show navKey;
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/lucky_gift_remote.dart';

/// The newest round already announced, so a send that pays nothing does not repeat an old win.
int _announcedRound = 0;

/// Asks the server what the gift just sent paid, and shows it once. The win was decided and paid on
/// the server; this only reports it. A round older than a few minutes belongs to another send and is
/// left alone, so the card never shows up out of nowhere.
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

  final context = navKey.currentContext;
  final messenger = context == null ? null : ScaffoldMessenger.maybeOf(context);
  if (messenger == null) {
    return;
  }

  final multiplier = round['multiplier'];
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 4),
      backgroundColor: const Color(0xFF7A1FA2),
      content: Row(
        children: [
          const Text('🎉 ', style: TextStyle(fontSize: 18)),
          Expanded(
            child: Text(
              'Jackpot ${multiplier}x! Kamu menang $win koin',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
  );
}
