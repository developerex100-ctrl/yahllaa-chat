// The one file that differs between the tree the goldens were recorded on (the looks drawn by the themes feature's AppTheme.profile) and the tree that
// moved them (the looks of `profile.me`, registered by the profile feature): how to ask for the "me" tab in a look.
import 'package:flutter/widgets.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/menu_places.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/profile/profile_me_looks.dart';
import 'package:general/src/features/profile/profile_places.dart';
import 'package:general/src/features/ui_theme/theme_screens.dart';

const List<String> meLooks = ['classic', 'header_art', 'grid', 'chips', 'mico'];

/// The app as the profile installs it: it fills the page place and registers its looks; the chosen look is what the server says.
void meLookSetUp(String look) {
  Places.register(menuPagePlace, profilePageEntry);
  registerProfileMeLooks();
  if (look != 'classic') Look.apply({profileMePoint: look});
}

void meLookTearDown() {
  Look.reset();
  lookRegistry.clear();
}

Widget meLookPage(String look) => buildProfileScreen();
