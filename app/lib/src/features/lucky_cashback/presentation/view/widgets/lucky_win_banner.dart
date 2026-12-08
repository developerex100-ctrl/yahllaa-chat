import 'package:flutter/material.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_outcome.dart';
import 'package:general/src/features/lucky_cashback/lucky_cashback_strings.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_parts.dart';

/// The banner across the top of the screen for a win everybody should see: the winner's photo and name, "Won 750000 by sending
/// <gift>", and the multiplier on the right ("x250 Times"). It slides in from the side; the controller takes it away.
class LuckyWinBanner extends StatefulWidget {
  const LuckyWinBanner({super.key, required this.outcome});

  final LuckyCashbackOutcome outcome;

  @override
  State<LuckyWinBanner> createState() => _LuckyWinBannerState();
}

class _LuckyWinBannerState extends State<LuckyWinBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.outcome;
    final sentence = LuckyCashbackStrings.of('won_by_sending', {'coins': '\u0001', 'gift': o.giftName}).split('\u0001');
    const white = TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, height: 1.2);

    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(1.1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFB81F8E), Color(0xFF7A1FD1), Color(0xFF3B1A9E)],
          ),
          borderRadius: BorderRadius.circular(29),
          border: Border.all(color: const Color(0xFFFFD86B), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x88FFC21A), blurRadius: 12)],
        ),
        child: Row(
          children: [
            LuckyAvatar(image: o.sender.image, name: o.sender.name, size: 44, borderWidth: 2),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.sender.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: white.copyWith(fontSize: 12)),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: sentence.first),
                      const WidgetSpan(alignment: PlaceholderAlignment.middle, child: LuckyCoin(size: 14)),
                      TextSpan(
                        text: LuckyCashbackStrings.coins(o.win),
                        style: const TextStyle(color: Color(0xFFFFE600), fontWeight: FontWeight.w800),
                      ),
                      if (sentence.length > 1) TextSpan(text: sentence.last),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: white,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                LuckyOutlinedText('x${o.multiplier}', size: 24, edgeWidth: 3, italic: true),
                Text(
                  LuckyCashbackStrings.of('times'),
                  style: const TextStyle(color: Color(0xFFFFD86B), fontSize: 11, fontWeight: FontWeight.w800, height: 1.1),
                ),
              ],
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}
