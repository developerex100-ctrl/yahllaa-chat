// The people I follow, the people who follow me and the people he follows are three names, and the English a person reads
// is "Following" / "Followers" on both pages: the key tells my page from his page, the server's texts carry the words.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:general/src/features/profile/social/social_strings.dart';

void main() {
  test('my page and his page ask for different keys', () {
    final keys = {ProfileStrings.myFollowing, ProfileStrings.myFollowers, ProfileStrings.theirFollowing};
    expect(keys, hasLength(3));
  });

  test('the profile and the social folder name the same keys', () {
    expect(ProfileStrings.myFollowing, SocialStrings.myFollowing);
    expect(ProfileStrings.myFollowers, SocialStrings.myFollowers);
    expect(ProfileStrings.theirFollowing, SocialStrings.theirFollowing);
  });
}
