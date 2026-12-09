import 'package:flutter/material.dart';
import 'package:general/src/core/base/place_value.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_combo.dart';
import 'package:general/src/features/gift/domain/gift_lucky_port.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_page.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_config.dart';
import 'package:general/src/features/lucky_cashback/lucky_cashback_strings.dart';
import 'package:general/src/features/lucky_cashback/presentation/lucky_cashback_controller.dart';
import 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_keep_giving_button.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_fly.dart';

/// The lucky seat of the gift sheet, taken by the lucky cashback add-on ([GiftLucky.provide]).
///
/// The sheet already checked the selection and priced one round when it calls [startCombo]; from there the combo is the
/// controller's: what was picked then (the gift, the count, the people) stays the same for the whole combo.
class LuckyCashbackPort implements GiftLuckyPort {
  LuckyCashbackPort(this.controller);

  final LuckyCashbackController controller;

  /// The round leaves the sender: the gift is thrown to the seats it went to (the base's flying gift),
  /// instead of the full-screen banner a normal gift plays.
  @override
  void fly({required String image}) => LuckyFly.send(image: image);

  static int _coins() => int.tryParse(PlaceValue.listenable<String>('wallet.balance', 'coins').value ?? '') ?? 0;

  @override
  void startCombo(GiftTransport transport) {
    final gift = GiftScreen.chosenGift;
    final recipients = [
      for (final picked in GiftUser.userSelected.value.values)
        if (picked.userId.isNotEmpty) picked.userId
    ];
    if (gift == null || gift.id == null || recipients.isEmpty) return;
    controller.startCombo(
      LuckyCashbackTarget(
        place: giftTargetOf(transport) ?? LuckyCashbackConfig.defaultPlace,
        placeId: transport.placeId,
        giftId: '${gift.id}',
        unitPrice: gift.price ?? 0,
        recipientIds: recipients,
        picked: GiftBottomBar.numberOfGift.value,
      ),
      balance: _coins(),
    );
  }

  @override
  void endCombo() => controller.endCombo();

  @override
  Widget candy({
    required GiftTransport transport,
    required bool showData,
    required List<Color> gradientColors,
  }) {
    return LuckyKeepGivingButton(controller: controller, colors: gradientColors);
  }

  @override
  Widget wrapSendErrors(Widget child) => _LuckySendErrors(controller: controller, child: child);

  /// The combo is over: the sheet shows its own send button again.
  static void closeCandy() {
    if (GiftCombo.active.value == TypeCandy.luckyCandy) GiftCombo.active.value = TypeCandy.non;
  }
}

/// Tells the sender why a lucky send was refused (a toast over the sheet), and sends them to recharge when their coins ran out.
class _LuckySendErrors extends StatefulWidget {
  const _LuckySendErrors({required this.controller, required this.child});

  final LuckyCashbackController controller;
  final Widget child;

  @override
  State<_LuckySendErrors> createState() => _LuckySendErrorsState();
}

class _LuckySendErrorsState extends State<_LuckySendErrors> {
  @override
  void initState() {
    super.initState();
    widget.controller.error.addListener(_onError);
  }

  @override
  void dispose() {
    widget.controller.error.removeListener(_onError);
    super.dispose();
  }

  void _onError() {
    final error = widget.controller.error.value;
    if (error == null || !mounted) return;
    widget.controller.error.value = null;
    if (error == 'insufficient') {
      final target = widget.controller.target;
      Places.call('wallet.spend_shortfall', {
        'context': context,
        'price': target?.tapCost ?? 0,
        'balance': LuckyCashbackPort._coins(),
        'fixedPalette': true,
      });
      return;
    }
    AppToast.error(context, error == 'send_failed' || error == 'closed' ? LuckyCashbackStrings.of(error) : error);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
