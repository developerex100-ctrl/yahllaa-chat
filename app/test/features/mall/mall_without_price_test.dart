import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/data/model/mall_model.dart';

/// A server with no wallet sends the catalogue with no price: the item is shown and has nothing to buy with.
void main() {
  test('an item with no price in the answer has no price and cannot be bought', () {
    final item = MallModel.fromJson({'id': '5', 'name': 'frame', 'image_type': 'png'});

    expect(item.price, isNull);
    expect(item.hasPrice, isFalse);
  });

  test('an item with a price keeps it', () {
    final item = MallModel.fromJson({'id': '5', 'price': 100, 'image_type': 'png'});

    expect(item.price, 100);
    expect(item.hasPrice, isTrue);
  });
}
