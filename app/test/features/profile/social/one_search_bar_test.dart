import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The profile had its own `CustomSearchBar` next to the one the user-search screen declares (two classes of one name, one of them unused
/// and drawn by hand): the search box is the kit's `AppSearchField`, nothing in the profile re-draws it.
void main() {
  test('no file of the profile declares a search bar of its own', () {
    final files = Directory('lib/src/features/profile').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final f in files) {
      expect(f.readAsStringSync().contains('class CustomSearchBar'), isFalse, reason: f.path);
    }
  });
}
