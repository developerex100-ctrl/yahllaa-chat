import 'package:flutter/material.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_outcome.dart';
import 'package:general/src/features/lucky_cashback/presentation/lucky_cashback_controller.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_combo_strip.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_win_banner.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_win_orb.dart';

/// The layer the lucky cashback draws over a place: the banner at the top, the ball in the middle and the combo strip above the
/// chat. It takes no touch (the place under it stays usable) and draws nothing while nobody is winning.
///
/// Put it at the top of the place's Stack (`Positioned.fill`), or let the module's strip slot do it.
class LuckyCashbackOverlay extends StatelessWidget {
  const LuckyCashbackOverlay({super.key, required this.controller});

  final LuckyCashbackController controller;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: media.padding.top + 48,
            left: 12,
            right: 12,
            child: ValueListenableBuilder<LuckyCashbackOutcome?>(
              valueListenable: controller.banner,
              builder: (_, outcome, __) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: outcome == null
                    ? const SizedBox.shrink()
                    : LuckyWinBanner(key: ValueKey('banner_${outcome.roundId}'), outcome: outcome),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.12),
            child: ValueListenableBuilder<LuckyCashbackOutcome?>(
              valueListenable: controller.ball,
              builder: (_, outcome, __) => outcome == null
                  ? const SizedBox.shrink()
                  : LuckyWinOrb(key: ValueKey('ball_${outcome.roundId}'), outcome: outcome, onDone: controller.ballDone),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: media.size.height * 0.36,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ValueListenableBuilder<LuckyCashbackOutcome?>(
                valueListenable: controller.strip,
                builder: (_, outcome, __) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: outcome == null
                      ? const SizedBox.shrink()
                      : FittedBox(
                          key: ValueKey('strip_${outcome.sender.id}_${outcome.comboId}'),
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: LuckyComboStrip(outcome: outcome),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
