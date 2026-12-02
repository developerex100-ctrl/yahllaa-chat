// A coin amount on the store screen (the balance in the bar over the products, the price on a product card) is a text, so it is painted with the
// panel's text ink, the same as the name over it. The coin beside it is the picture that is gold. The gold role is the colour of a coin, not of a
// word: 1.4:1 on a white card in the light look (store_prices_and_buy_buttons_read_on_every_identity_test holds the number on the sixteen looks).
// The warning role is the colour of an alert, so a price in it reads as a warning.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const dir = 'lib/src/features/mall/presentation/mall/view';

  String roleAfter(String file, RegExp anchor) {
    final src = File('$dir/$file').readAsStringSync();
    // painted by colorExt(AppRole.*), or by an AppText style (its default ink is the text ink)
    final found = RegExp('${anchor.pattern}[\\s\\S]*?(?:\\.colorExt\\(\\s*(AppRole\\.\\w+)|AppText\\.\\w+\\(context(?:,\\s*color:\\s*(AppRole\\.\\w+))?\\))').firstMatch(src);
    expect(found, isNotNull, reason: '$file: the coin amount is not painted through colorExt(AppRole.*) or an AppText style');
    return found!.group(1) ?? found.group(2) ?? 'AppRole.textPrimary';
  }

  test('the balance in the store bar is the text ink', () {
    expect(roleAfter('components/mall_tab_bar_view.dart', RegExp(r"'wallet\.balance', 'snapshot'")), 'AppRole.textPrimary');
  });

  test('the price on a product card is the text ink', () {
    expect(roleAfter('widgets/mall_product_item.dart', RegExp(r'\(widget\.data\)\.price\.toString\(\)')), 'AppRole.textPrimary');
  });

  test('no coin amount of the store screen is painted with the warning or the gold role', () {
    for (final file in ['components/mall_tab_bar_view.dart', 'widgets/mall_product_item.dart']) {
      final src = File('$dir/$file').readAsStringSync();
      expect(src, isNot(contains('AppRole.warning')), reason: file);
      expect(src, isNot(contains('AppRole.gold')), reason: file);
    }
  });
}
