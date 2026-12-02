// the Birthday and Country rows of the edit screen showed English in Arabic because the row passed the string constant
// (`subtitle: PersonalDataStrings.birthDay`) and not `.tr()`. A widget argument that is a bare *Strings constant is a text the language
// never reaches: in the profile feature every `title|subtitle|label|hintText|tooltip: XStrings.y` must end in `.tr()` (or be a key handed on).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final bare = RegExp(r'\b(?:title|subtitle|subTitle|label|labelText|hintText|tooltip|semanticLabel)\s*:\s*[A-Za-z]+Strings\.\w+\s*[,)]');

  List<String> found(String text) {
    final out = <String>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (bare.hasMatch(lines[i])) out.add('${i + 1}: ${lines[i].trim()}');
    }
    return out;
  }

  test('no widget text in the profile feature is a bare strings constant', () {
    final bad = <String>[];
    for (final f in Directory('lib/src/features/profile').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final hit in found(f.readAsStringSync())) {
        bad.add('${f.path}:$hit');
      }
    }
    expect(bad, isEmpty);
  });

  test('the guard sees a bare constant (mutation)', () {
    expect(found('    subtitle: PersonalDataStrings.birthDay,'), hasLength(1));
    expect(found('    subtitle: PersonalDataStrings.birthDay.tr(),'), isEmpty);
  });
}
