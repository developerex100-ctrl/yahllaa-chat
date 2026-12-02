// A SCREENSHOT TOOL, not a regression test: does nothing unless MOMENT_SHOTS (the output folder) is set.
// Draws the moment card with the gift button (no gifts / 12 gifts, light and dark, English and Arabic) and the full screen picture with its
// words, over the walk harness. The test engine does not decode a picture file: the picture area is the kit's placeholder, and the viewer is drawn
// on a solid light backdrop so its gradients and glass circles show.
//
// Two runs (the fonts differ): the English shots use the app's own font (Noto Sans); the Arabic ones set MOMENT_SHOT_ARABIC=<the Moment ar.json>
// and use Arial (the one font on the machine with the Arabic letters), with the texts of that file (nothing written in the code).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_details/moment_details_screen.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

void main() {
  final out = Platform.environment['MOMENT_SHOTS'];
  final arabicFile = Platform.environment['MOMENT_SHOT_ARABIC'];
  final enabled = out != null && out.isNotEmpty;
  final ar = arabicFile != null && arabicFile.isNotEmpty;
  late Map<String, dynamic> arabic;

  setUpAll(() async {
    if (!enabled) return;
    if (ar) {
      final bytes = File('C:/Windows/Fonts/arial.ttf').readAsBytesSync();
      final loader = FontLoader('AppFont')..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
      await loader.load();
      await initializeDateFormatting('ar');
      await initializeDateFormatting('en');
      arabic = (jsonDecode(File(arabicFile).readAsStringSync()) as Map).cast<String, dynamic>();
    } else {
      await loadWalkFonts();
    }
    Directory(out).createSync(recursive: true);
  });
  setUp(() {
    walkSetUp();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    Places.register('gift.open', PlaceEntry(id: 'gift', data: {'call': (Map<String, Object?> a) async => <String, Object?>{}}));
  });
  tearDown(walkTearDown);

  String ago(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

  MomentEntity moment({int gifts = 0, String text = 'A little break from the busy day', Duration age = const Duration(hours: 1)}) =>
      MomentModel.fromJson({...serverMoment(id: 5, userId: 9, text: text, likes: 1, comments: 0, images: ['moments/a.jpg']), 'gifts_count': gifts, 'created_at': ago(age)});

  void load(bool rtl) => Localization.load(Locale(rtl ? 'ar' : 'en'), translations: Translations(rtl ? arabic : <String, dynamic>{}));

  /// The pictures of the card and the viewer (the gift box) are assets: they decode on the real event loop, not on the test's clock.
  Future<void> warm(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Widget card(MomentEntity m) => Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(12), child: MomentFeedCard(moment: m, index: 0, type: MomentType.popular, bloc: di<MomentBloc>())));

  if (!ar) {
    for (final dark in [false, true]) {
      for (final gifts in [0, 12]) {
        testWidgets('card ${dark ? 'dark' : 'light'} gifts $gifts', (tester) async {
          await pumpWalk(tester, card(moment(gifts: gifts, age: const Duration(hours: 8))), dark: dark);
          await warm(tester);
          await shot(tester, 'card-${dark ? 'dark' : 'light'}-gifts$gifts');
        }, skip: !enabled);
      }
    }

    for (final long in [false, true]) {
      testWidgets('viewer ${long ? 'long text' : 'short text'}', (tester) async {
        final m = moment(gifts: 12, text: long ? List.filled(14, 'A little break from the busy day').join(' ') : 'A little break from the busy day');
        await pumpWalk(
          tester,
          Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MomentViewerRoute(
                      builder: (_) => MomentDetailstScreen(
                          momentBloc: di<MomentBloc>(), momentId: 5, type: MomentType.popular, currentMoment: m, currentMomentIndex: 0, imageIndex: 0, onComment: () {}, onShare: () {}, backdrop: const Color(0xFFE8E8EC)),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await warm(tester);
        await shot(tester, 'viewer-${long ? 'long' : 'short'}');
      }, skip: !enabled);
    }
  } else {
    for (final gifts in [0, 12]) {
      testWidgets('card arabic light gifts $gifts', (tester) async {
        load(true);
        await pumpWalk(tester, card(moment(gifts: gifts, text: 'استراحة صغيرة من اليوم المزدحم', age: const Duration(hours: 8))), rtl: true, arabic: arabic);
        load(true);
        await warm(tester);
        await shot(tester, 'card-arabic-light-gifts$gifts');
      }, skip: !enabled);
    }
  }
}
