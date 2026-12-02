import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'profile_folder_fakes.dart';
import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show AppRole, MyDataModel, StringManager;
import 'package:general/src/features/profile/domain/profile_use_case/replace_cover_image_uc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/bloc/edit_information/edit_information_bloc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/edit_profile_screen.dart';
import 'package:get_it/get_it.dart';

import 'profile_walk_harness.dart';

class _AddInfo implements ProfileAddInfoUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Replace implements ReplaceCoverImageUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The photos page (cover, life, travel and three more): empty and full, light and dark, left-to-right and right-to-left.
/// Nothing overflows, every tile offers camera and album (and delete when it holds a photo), and the identity card under the
/// tiles is the signed-in user's: letter avatar without a picture, and it follows the data.
void main() {
  setUp(() {
    walkSetUp();
  });
  tearDown(walkTearDown);

  Future<WalkBloc> pumpGallery(WidgetTester tester, Map<String, Object?> me, {bool dark = false, bool rtl = false, double scale = 1}) async {
    final bloc = await pumpWalk(tester, const SizedBox(), dark: dark, rtl: rtl, textScale: scale, me: me, over: false);
    GetIt.instance.registerSingleton<EditInformationBloc>(EditInformationBloc(addInfoUc: _AddInfo(), replaceCoverImageUseCase: _Replace()));
    unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const AddMultiPicture(isInProfile: false))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return bloc;
  }

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('photos page ${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'} x$scale draws without errors', (tester) async {
          await pumpGallery(tester, myFull, dark: dark, rtl: rtl, scale: scale);
          expect(tester.takeException(), isNull);
          expect(find.byType(ImageTile), findsNWidgets(6));
          expect(find.text('Sara'), findsOneWidget);
        });
      }
    }
  }

  testWidgets('an empty tile offers camera and album, and no delete', (tester) async {
    await pumpGallery(tester, myFull);
    await tester.tap(find.byType(ImageTile).first);
    await tester.pumpAndSettle();
    expect(find.text(StringManager.takePhoto.tr()), findsOneWidget);
    expect(find.text(StringManager.selectFromAlbum.tr()), findsOneWidget);
    expect(find.text(StringManager.delete.tr()), findsNothing);
  });

  testWidgets('the identity card of a user with no picture draws the letter avatar', (tester) async {
    await pumpGallery(tester, myFull);
    expect(find.text('S'), findsOneWidget);
  });

  testWidgets('the identity card follows the signed-in user\'s data after an edit', (tester) async {
    final bloc = await pumpGallery(tester, myFull);
    bloc.setMe(MyDataModel.fromJson({...myFull, 'name': 'Sara K', 'bio': 'Changed bio'}));
    await tester.pump();
    await tester.pump();
    expect(find.text('Sara K'), findsOneWidget);
    expect(find.text('Changed bio'), findsOneWidget);
  });

  testWidgets('the tag on the big tile sits at the reading start: left in ltr, right in rtl', (tester) async {
    for (final rtl in [false, true]) {
      await pumpGallery(tester, myFull, rtl: rtl);
      final tile = tester.getRect(find.byType(ImageTile).first);
      final tag = tester.getCenter(find.text('Cover photo'));
      expect(tag.dx < tile.center.dx, !rtl, reason: rtl ? 'rtl: tag on the right half' : 'ltr: tag on the left half');
      await tester.pumpWidget(const SizedBox());
      await GetIt.instance.reset();
      registerProfileFolderFakes();
    }
  });

  testWidgets('the corner stripe of the big tile is the accent of the theme, not a fixed red', (tester) async {
    await pumpGallery(tester, myFull);
    final stripe = find.descendant(
      of: find.byType(ImageTile).first,
      matching: find.byWidgetPredicate((w) => w is PositionedDirectional && w.top == 0 && w.end == 0),
    );
    expect(stripe, findsOneWidget);

    final box = tester.widget<Container>(find.descendant(of: stripe, matching: find.byType(Container))).decoration! as BoxDecoration;
    expect(AppRole.accent, isNot(AppRole.danger), reason: 'the two must differ, or this case cannot tell them apart');
    expect(box.color, AppRole.accent);
  });
}
