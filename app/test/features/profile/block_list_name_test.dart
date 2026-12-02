import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/social/social_strings.dart';

/// the owner's name for the personal block screen and its settings row is one: "Block list".
void main() {
  test('the settings row and the screen title are named Block list', () {
    expect(SocialStrings.blockedList, 'Block list');
  });
}
