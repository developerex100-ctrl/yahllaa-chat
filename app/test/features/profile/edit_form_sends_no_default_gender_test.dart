import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The gender is chosen once, at sign-up. The edit screen posted `gender=1` with every save, so a user who
/// signed up as female could not change a name, a bio or a photo: the server refused the whole save. The request builder must send the
/// gender only when the caller chose one.
void main() {
  test('the profile update request carries no default gender', () {
    final source = File('lib/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart').readAsStringSync();

    expect(source.contains('params.gender ?? 1'), isFalse, reason: 'a default gender turns every edit into a gender change');
    expect(RegExp(r'if \(params\.gender != null\) "gender": params\.gender').allMatches(source).length, 1, reason: "one form map for the request, with or without a photo");
  });
}
