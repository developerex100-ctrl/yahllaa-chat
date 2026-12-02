import 'package:general/src/core/base/slots.dart' show StripItem;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room_boom/presentation/view/super_boom_controller.dart';
import 'package:general/src/features/room_boom/room_boom_module.dart';
import 'package:general/src/features/special_message/presentation/special_message_controller.dart';
import 'package:general/src/features/special_message/special_message_module.dart';

void main() {
  test('the special message add-on and the boom each register their banner at their order (the game banner is the games_utd add-on)', () {
    expect(specialMessageBannerSlot.order, 30);
    expect(specialMessageBannerSlot.feature, 'special_message');
    expect(specialMessageBannerSlot.gated, isTrue);
    expect(roomBoomBannerSlot.order, 50);
  });

  testWidgets('special message and boom draw nothing without data',
      (tester) async {
    SuperBoomController.currentBomb.value = null;
    SpecialMessageController().isShowing.value = false;
    for (final builder in [
      specialMessageBannerSlot.builder,
      roomBoomBannerSlot.builder,
    ]) {
      await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(builder: (c) => builder(c, const StripItem(id: 't', kind: 'k'), () {}))));
      expect(find.byType(SizedBox), findsOneWidget);
    }
  });
}
