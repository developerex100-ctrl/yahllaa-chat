import 'package:flutter/material.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_outcome.dart';
import 'package:general/src/features/lucky_cashback/lucky_cashback_strings.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_parts.dart';

/// The strip above the chat while somebody is on a lucky combo: their photo and name, the gift with the combo count ("x3"), and
/// what the last send gave back ("+15000"). The count bumps each time it grows.
class LuckyComboStrip extends StatelessWidget {
  const LuckyComboStrip({super.key, required this.outcome});

  final LuckyCashbackOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    return Container(
      height: 56,
      padding: const EdgeInsets.only(left: 4, right: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF7A2E12), Color(0xFFD9772B), Color(0x00D9772B)], stops: [0, 0.55, 1]),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LuckyAvatar(image: o.sender.image, name: o.sender.name, size: 46, borderWidth: 2),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 96),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.sender.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                ),
                Text(
                  o.giftName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFFFE9A8), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (o.giftImage.isNotEmpty)
            Image.network(o.giftImage, width: 38, height: 38, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 38)),
          const SizedBox(width: 4),
          // a new key per count: the number pops again every time the combo grows
          TweenAnimationBuilder<double>(
            key: ValueKey('combo_${o.comboId}_${o.combo.count}'),
            tween: Tween(begin: 1.6, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
            child: LuckyOutlinedText('x${o.combo.count}', size: 24, edgeWidth: 3, italic: true),
          ),
          const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFD9261C), Color(0xFF8E0B0B)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFFD86B), width: 1.5),
                ),
                child: LuckyOutlinedText('+${LuckyCashbackStrings.coins(o.totalWin)}', size: 18, edgeWidth: 2.5, italic: true),
              ),
              const Positioned(right: -6, bottom: -9, child: LuckyProTag(scale: 0.9)),
            ],
          ),
        ],
      ),
    );
  }
}

/// The chat line of a finished combo: "Won 6275000 in total by sending 1x125000 coins". A place puts it in its own chat list.
class LuckyWinLine extends StatelessWidget {
  const LuckyWinLine({super.key, required this.outcome});

  final LuckyCashbackOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    final text = LuckyCashbackStrings.of('total_won_line', {
      'coins': '\u0001',
      'count': '${o.combo.count}',
      'cost': LuckyCashbackStrings.coins(o.combo.count == 0 ? 0 : o.combo.cost ~/ o.combo.count),
    }).split('\u0001');
    const style = TextStyle(color: Colors.white, fontSize: 14, height: 1.3);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(color: const Color(0x66301A4D), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LuckyAvatar(image: o.sender.image, name: o.sender.name, size: 22, borderWidth: 1),
              const SizedBox(width: 6),
              Flexible(
                child: Text(o.sender.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: text.first),
              const WidgetSpan(alignment: PlaceholderAlignment.middle, child: LuckyCoin(size: 14)),
              TextSpan(text: LuckyCashbackStrings.coins(o.combo.win), style: const TextStyle(color: Color(0xFFFFC21A), fontWeight: FontWeight.w700)),
              if (text.length > 1) TextSpan(text: text.last, style: const TextStyle(color: Color(0xFFFFE9A8))),
            ]),
            style: style,
          ),
          const SizedBox(height: 4),
          const LuckyProTag(scale: 0.9),
        ],
      ),
    );
  }
}
