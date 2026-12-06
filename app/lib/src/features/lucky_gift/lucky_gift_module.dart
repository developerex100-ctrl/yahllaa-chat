import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

import 'package:general/src/core/base/feature_module.dart';
import 'package:general/src/features/gift/domain/gift_lucky_port.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_candy.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_fly.dart';

/// The lucky gifts add-on: the seat the gift sheet asks for the lucky path.
///
/// The server owns the roll (a gift the owner marked lucky pays its sender on
/// `GiftSent`), so this add-on owns only the sheet's side of it: it makes the
/// `lucky_gift` category reachable, draws the repeated-send strip, and keeps
/// the sheet on the lucky path until the session window passes.
class LuckyGiftModule implements FeatureModule {
  @override
  void registerDependencies(GetIt di) {
    GiftLucky.provide(const LuckyGiftPortImpl());
  }

  @override
  Route<dynamic>? generateRoute(RouteSettings settings) => null;
}

/// What the sheet calls. Every method is a thin door onto the strip below: the
/// first round is sent when the strip first builds, not here, because only then
/// is the sheet's selection (gift, count, recipients) on screen to read.
class LuckyGiftPortImpl implements GiftLuckyPort {
  const LuckyGiftPortImpl();

  @override
  Widget wrapSendErrors(Widget child) => child;

  @override
  Widget candy({
    required GiftTransport transport,
    required bool showData,
    required List<Color> gradientColors,
  }) =>
      LuckyCandy(
        transport: transport,
        gradientColors: gradientColors,
        onExpired: endCombo,
      );

  /// The sheet's lucky send button was pressed: the strip is drawn next, and
  /// its first build sends round one.
  @override
  void startCombo(GiftTransport transport) {}

  /// The session window passed (or the sheet closed): back to the plain box.
  @override
  void endCombo() => GiftBottomBar.typeCandy.value = TypeCandy.non;

  /// A round left the sender: the gift is thrown to the seats it went to.
  @override
  void fly({required String image}) => LuckyFly.send(image: image);
}
