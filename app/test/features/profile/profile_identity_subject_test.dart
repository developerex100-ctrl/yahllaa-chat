// What the identity block of a profile is told about a user: every field comes from the user as the server sent it.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/presentation/common/profile_identity_subject.dart';

UserEntity _user(Map<String, Object?> extra) => UserModel.fromJson({
      'id': 9,
      'name': 'Omar',
      'uid': '7654321',
      'country': {'id': 1, 'iso': 'EG', 'flag': 'https://x.test/eg.png'},
      'profile': {'age': 30, 'gender': 1, 'image': 'a.jpg'},
      ...extra,
    });

void main() {
  test('the id, name, picture, age, gender and the country come from the user', () {
    final s = profileIdentitySubject(_user({}));
    expect(s.userId, '9');
    expect(s.name, 'Omar');
    expect(s.image, 'a.jpg');
    expect(s.age, 30);
    expect(s.gender, 1);
    expect(s.flagIso, 'EG');
    expect(s.flagImage, 'https://x.test/eg.png');
  });

  test('the gender of the profile card wins; with none there the top-level one; with none at all it is unknown', () {
    expect(profileIdentitySubject(_user({'profile': {'age': 20, 'gender': 2}})).gender, 2);
    expect(profileIdentitySubject(_user({'profile': {'age': 20}, 'gender': 2})).gender, 2);
    expect(profileIdentitySubject(_user({'profile': {'age': 20}})).gender, isNull);
  });

  test('a user with no id has no user id (the directory is not asked)', () {
    expect(profileIdentitySubject(null).userId, isNull);
    expect(profileIdentitySubject(UserModel.fromJson(const {'name': 'x'})).userId, isNull);
  });

  test('a hidden country is hidden, unless the big profile asks to see it', () {
    final hidden = _user({'country_hidden': true});
    expect(profileIdentitySubject(hidden).flagHidden, isTrue);
    expect(profileIdentitySubject(hidden, ignoreHiddenFlag: true).flagHidden, isFalse);
    expect(profileIdentitySubject(_user({})).flagHidden, isFalse);
  });
}
