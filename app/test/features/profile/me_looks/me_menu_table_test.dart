// The header-art look (naqi) draws the rows other features register through its own table (themes_profile_menu.dart):
// a row it names (agency) goes first with the look's own icon and title, a row it does not name stays standard.
// (The profile alone has only the classic card: features/profile/profile_menu_spots_render_test.dart.)

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/profile/me_looks/me_menu_table.dart';

ProfileMenuEntry _entry(String id) => ProfileMenuEntry(
      id: id,
      order: 1,
      titleKey: 'own_$id',
      iconBuilder: (_) => const SizedBox.shrink(),
      onTap: (_) {},
    );

void main() {
  test('header-art puts the agency row first and leaves an unnamed row standard', () {
    expect(meMenuSpot(_entry('agency'), MeMenuSkin.headerArt), MeMenuSpot.first);
    expect(meMenuSpot(_entry('some_other_feature'), MeMenuSkin.headerArt), MeMenuSpot.standard);
  });

  test('an unnamed row draws its own title in every look', () {
    for (final skin in MeMenuSkin.values) {
      expect(meMenuTitle(_entry('some_other_feature'), skin), 'own_some_other_feature');
    }
  });
}
