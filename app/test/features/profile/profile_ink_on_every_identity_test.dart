// The brand colour of the panel is a fill, not an ink: the profile feature drew text, icons and field lines in `ColorManager.primary`, which
// reads 1.43:1, 1.38:1, 1.35:1 and 1.06:1 on the page for a yellow on cream, a pastel, a yellow and a white identity in the light look. Held on
// the eight identities the server computes, in both looks (16 looks): the ink of a text, an icon or a line is `AppRole.actionInk` (the brand colour
// where it reads 4.5:1 on the card and on the page, the same colour a little deeper where it does not), and the ink laid on a brand fill is
// `AppRole.onAccent`.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/personal_data_places.dart';
import 'package:general/src/features/profile/presentation/common/profile_gender_widget.dart';
import 'package:general/src/features/profile/presentation/profile/view/components/counter_widget.dart';

import '../../core/ui/conversation_kit_helpers.dart';
import '../../core/ui/identity_roles.dart';

void main() {
  const readable = 4.5;

  String ratio(Color a, Color b) => '${contrast(a, b).toStringAsFixed(2)}:1';

  forEveryIdentity('the ink of a text, an icon or a line reads 4.5:1 on the card and on the page', (tester, identity, look) async {
    for (final (name, surface) in [('card', AppRole.surface), ('page', ColorManager.role.background)]) {
      expect(contrast(AppRole.actionInk, surface), greaterThanOrEqualTo(readable), reason: 'actionInk on the $name ($identity, ${look.name}): ${ratio(AppRole.actionInk, surface)}');
    }
  });

  forEveryIdentity('the number on the red dot of a counter reads on the dot', (tester, identity, look) async {
    await tester.pumpWidget(kitHost(const Center(child: CounterWidget(count: '7', child: SizedBox(width: 40, height: 40)))));
    await tester.pump();
    final dot = tester.widget<Container>(find.ancestor(of: find.text('7'), matching: find.byType(Container)).first);
    final fill = (dot.decoration! as BoxDecoration).color!;
    final ink = tester.widget<Text>(find.text('7')).style!.color!;
    expect(fill, ColorManager.primary, reason: 'the dot is the brand fill');
    expect(contrast(ink, fill), greaterThanOrEqualTo(readable), reason: 'the number on the dot ($identity, ${look.name}): ${ratio(ink, fill)}');
  });

  for (final (sex, gender, mark) in [('female', 2, Icons.female), ('male', 1, Icons.male)]) {
    forEveryIdentity('the $sex mark of the age badge reads on the badge', (tester, identity, look) async {
      await tester.pumpWidget(kitHost(Center(child: ProfileGenderWidget(age: 25, gender: gender))));
      await tester.pump();
      final chip = AppRole.onDark;
      final icon = tester.widget<Icon>(find.byIcon(mark));
      expect(contrast(icon.color!, chip), greaterThanOrEqualTo(readable), reason: 'the $sex mark on the badge ($identity, ${look.name}): ${ratio(icon.color!, chip)}');
    });
  }

  forEveryIdentity('the birthday line, when it is the one being filled, and its marks read on the card and the page', (tester, identity, look) async {
    final field = birthdayFieldEntry.data['builder']! as PlaceWidgetBuilder;
    await tester.pumpWidget(kitHost(Builder(builder: (c) => field(c, {'values': <String, String>{}, 'set': (String k, String? v) {}, 'errors': null}))));
    await tester.pump();
    final decoration = tester.widget<TextField>(find.byType(TextField)).decoration!;
    final line = (decoration.focusedBorder! as UnderlineInputBorder).borderSide.color;
    for (final (name, surface) in [('card', AppRole.surface), ('page', ColorManager.role.background)]) {
      expect(contrast(line, surface), greaterThanOrEqualTo(readable), reason: 'the focused line on the $name ($identity, ${look.name}): ${ratio(line, surface)}');
    }
  });

  forEveryIdentity('the ink laid on a brand fill (the dot, the save button, the label) reads on the fill', (tester, identity, look) async {
    expect(contrast(AppRole.onAccent, ColorManager.primary), greaterThanOrEqualTo(readable), reason: 'onAccent on the brand fill ($identity, ${look.name}): ${ratio(AppRole.onAccent, ColorManager.primary)}');
  });

  test('the brand colour is named as a fill only, in the files that fill with it', () {
    // file (under lib/src/features/profile) -> how many times it may name the raw brand colour, every one of them a FILL with an ink laid on it
    // (or a faint tint): the dot of a counter, the label and the strip of a picture, the
    // save button, the wash behind the header. A text, an icon or a line takes `AppRole.actionInk`.
    const fills = <String, int>{
      'presentation/common/profile_gender_widget.dart': 1, // the base the mark is tinted from, toward the badge ink until it reads
      'presentation/profile/view/components/counter_widget.dart': 1,
      'presentation/profile/view/components/profile_body.dart': 1,
      'presentation/profile/view/page/edit_info_screen/add_multi_picture.dart': 2,
      'presentation/profile/view/page/edit_info_screen/components/edit_info_screen.dart': 1,
      'me_looks/grid/grid_header.dart': 1, // the fill of the camera badge (its ink is onAccent)
      'me_looks/mico/mico_ramps.dart': 1, // the one read of the accent the mico washes (header, first button) are made from
      'me_looks/me_colors.dart': 2, // the flat accent ramp the chips look fills its camera badge with
      'me_looks/palette/palette_me_spec.dart': 3, // the panel-role fallback of the gift pages' fixed colours (wash, wallet fill, decor): fills, read only when no palette is registered
    };
    final raw = RegExp(r'ColorManager\.primary\b|AppRole\.accent\b');
    final found = <String, int>{};
    final root = Directory('lib/src/features/profile');
    for (final f in root.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final rel = f.path.replaceAll('\\', '/').split('lib/src/features/profile/').last;
      var n = 0;
      for (final line in f.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        n += raw.allMatches(line).length;
      }
      if (n > 0) found[rel] = n;
    }
    expect(found, fills, reason: 'a raw brand colour outside the fills: use AppRole.actionInk for a text, an icon or a line');
  });
}
