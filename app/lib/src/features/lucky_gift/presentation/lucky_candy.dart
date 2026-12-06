import 'dart:async';

import 'package:flutter/material.dart';
import 'package:percent_indicator/percent_indicator.dart';

import 'package:general/src/core/base/place_value.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_affordability.dart';
import 'package:general/src/features/gift/domain/gift_combo.dart';
import 'package:general/src/features/gift/domain/gift_combo_session.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_strings.dart';
import 'package:general/src/features/gift/presentation/send/gift_batch_flow.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_page.dart';

/// The lucky strip: one round on build, one more on every tap, until the
/// session window passes without a tap.
///
/// Rounds leave through the same [GiftBatchFlow] the plain box uses, so a lucky
/// round draws its own gift in the place and is charged under its own
/// idempotency key exactly like a normal send. The server rolls for every round
/// that lands, and the app reads the roll back after each send.
class LuckyCandy extends StatefulWidget {
  const LuckyCandy({
    required this.transport,
    required this.gradientColors,
    required this.onExpired,
    super.key,
  });

  final GiftTransport transport;
  final List<Color> gradientColors;

  /// The session window passed, or the sender could not pay: the sheet goes
  /// back to the plain box.
  final VoidCallback onExpired;

  @override
  State<LuckyCandy> createState() => _LuckyCandyState();
}

class _LuckyCandyState extends State<LuckyCandy>
    with SingleTickerProviderStateMixin {
  late final GiftComboSession _session;
  late final AnimationController _ring;
  Timer? _close;
  int _rounds = 0;

  @override
  void initState() {
    super.initState();
    _session = GiftComboSession(
      // Taps ship continuously while the sender keeps tapping: a lucky gift is
      // not held back the way a normal batch is.
      delay: () => GiftCombo.luckyFlushInterval,
      onStart: (batch) =>
          GiftBatchFlow.start(gift: GiftScreen.chosenGift, batch: batch),
      onFlush: _flush,
    );
    _ring = AnimationController(vsync: this, duration: GiftCombo.luckySessionTimeout)
      ..forward();
    // The first round is the press of Send that opened this strip: it goes on
    // the first frame, once the sheet's selection is readable.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tap();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    // Whatever was tapped still leaves: it is never dropped.
    _session.dispose();
    _ring.dispose();
    super.dispose();
  }

  int get _myCoins =>
      int.tryParse(
        PlaceValue.listenable<String>('wallet.balance', 'coins').value ?? '',
      ) ??
      0;

  /// One more round: priced before anything is drawn or sent, the same guard the
  /// plain box uses.
  void _tap() {
    final gift = GiftScreen.chosenGift;
    final selected = GiftUser.userSelected.value.values.toList();
    final count = GiftBottomBar.numberOfGift.value;

    if (gift?.id == null || selected.isEmpty) {
      _expire();
      return;
    }

    final myCoins = _myCoins;
    final refusal = GiftBatchFlow.refuseTap(
      unitPrice: gift!.price ?? 0,
      add: count,
      open: _session.units,
      recipientCount: selected.length,
      myCoins: myCoins,
      // A lucky gift is bought, never spent from the bag.
      isBag: false,
    );

    if (refusal != null) {
      if (refusal == GiftSendRefusal.insufficientCoins) {
        Places.call('wallet.spend_shortfall', {
          'context': context,
          'price': (gift.price ?? 0) * count * selected.length,
          'balance': myCoins,
          'fixedPalette': true,
        });
      } else {
        AppToast.error(context, GiftStrings.noUsersSelected.tr());
      }
      _expire();
      return;
    }

    setState(() => _rounds += 1);
    _session.tap(count);
    _arm();
  }

  void _flush(GiftComboBatch batch) {
    final gift = GiftScreen.chosenGift;
    final selected = GiftUser.userSelected.value.values.toList();
    GiftBatchFlow.flush(
      batch: batch,
      gift: gift,
      giftId: '${gift?.id ?? ''}',
      recipientIds: [for (final user in selected) user.userId],
      recipientNames: [for (final user in selected) user.name],
      giftType: GiftBottomBar.giftType.value,
      myCoins: _myCoins,
      transport: widget.transport,
      bloc: di<GiftSendBloc>(),
    );
  }

  /// Every tap buys the session more time; the ring drains over exactly that.
  void _arm() {
    _close?.cancel();
    _close = Timer(GiftCombo.luckySessionTimeout, _expire);
    _ring
      ..duration = GiftCombo.luckySessionTimeout
      ..forward(from: 0);
  }

  void _expire() {
    _close?.cancel();
    _session.flush();
    if (mounted) widget.onExpired();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.gradientColors.isEmpty
        ? const [Color(0xFFFFB300), Color(0xFFFF6D00)]
        : widget.gradientColors;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _ring,
              builder: (context, child) => CircularPercentIndicator(
                radius: 15,
                lineWidth: 2.5,
                percent: (1 - _ring.value).clamp(0.0, 1.0).toDouble(),
                circularStrokeCap: CircularStrokeCap.round,
                progressColor: Colors.white,
                backgroundColor: Colors.white24,
                center: child,
              ),
              child: const Icon(Icons.bolt, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            Text(
              GiftStrings.luckyContinue.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (_rounds > 1) ...[
              const SizedBox(width: 6),
              Text(
                'x$_rounds',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
