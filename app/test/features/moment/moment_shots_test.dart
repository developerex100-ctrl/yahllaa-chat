// A SCREENSHOT TOOL, not a regression test: does nothing unless MOMENT_SHOTS and I18N_SERVER_REPO are set. Draws every screen of the moments
// (the feed empty / full / refused, a moment with its comments, the composer empty and typed, the gift rank, the profile tab) on the owner's
// kind of user, light and dark, English and Arabic (the Arabic is the server's own: I18N_SERVER_REPO names the backend checkout).
// The test font is arial (the app font does not load in a test); a square for a missing glyph is not a defect.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:general/src/core/index.dart' show di, Hive, KeysManager;
import 'package:general/src/features/moment/data/models/moment_gift_model.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/presentation/view/moment_search_screen.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/profile_moments_tab.dart';
import 'package:general/src/features/moment/presentation/view/component/add_moment/add_moment_screen.dart';
import 'package:general/src/features/moment/presentation/view/component/gift_list/gift_rank_screen.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';

import '../../support/translation_files.dart';
import 'moment_walk_content_test.dart' show openContent;
import 'moment_walk_harness.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['MOMENT_SHOTS'];
  final serverRepo = Platform.environment['I18N_SERVER_REPO'];
  final enabled = out != null && out.isNotEmpty && serverRepo != null && serverRepo.isNotEmpty;
  late Map<String, dynamic> arabic;
  late Map<String, dynamic> english;

  setUpAll(() async {
    if (!enabled) return;
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    arabic = translationsOf('ar', serverRepo: serverRepo);
    english = (jsonDecode(File('$serverRepo/Modules/Moment/Resources/i18n/app/en.json').readAsStringSync()) as Map).cast<String, dynamic>();
    Directory(out!).createSync(recursive: true);
  });
  setUp(() {
    walkSetUp();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  void load(bool rtl) => Localization.load(Locale(rtl ? 'ar' : 'en'), translations: Translations(rtl ? arabic : english));

  Future<void> draw(WidgetTester t, String name, Future<void> Function() pump, {required bool dark, required bool rtl}) async {
    await t.runAsync(() async {
      final box = await Hive.openBox(KeysManager.USER_BOX);
      await box.put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en');
    });
    load(rtl);
    await pump();
    load(rtl);
    await settle(t);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.pump();
    await shot(t, '${rtl ? 'ar' : 'en'}_${dark ? 'dark' : 'light'}_$name');
  }

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      final tag = '${rtl ? 'ar' : 'en'} ${dark ? 'dark' : 'light'}';

      Future<void> drawNew(WidgetTester t, String state, Future<void> Function() pump) async {
        await t.runAsync(() async {
          final box = await Hive.openBox(KeysManager.USER_BOX);
          await box.put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en');
        });
        load(rtl);
        await pump();
        load(rtl);
        await settle(t);
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
        await t.pump();
        await shot(t, '${rtl ? 'ar' : 'en'}-${dark ? 'dark' : 'light'}-$state');
      }

      final fiveMinutes = DateTime.now().subtract(const Duration(minutes: 5)).toUtc().toIso8601String();
      final twoHours = DateTime.now().subtract(const Duration(hours: 2)).toUtc().toIso8601String();
      final moments = [
        {...serverMoment(text: 'Good morning everyone, the weather is lovely today and the sunset was unreal.', comments: 14, likes: 129, firstComment: 'Good morning, beautiful shot', images: ['moments/a.png'], followsAuthor: true), 'created_at': fiveMinutes, 'user': serverUser(name: 'Ahmed Samir')},
        {...serverMoment(id: 6, userId: 12, text: 'Good morning from the coast', images: ['moments/b.png'], views: 800), 'created_at': twoHours, 'user': serverUser(id: 12, name: 'Noura Hoda')},
      ];

      // what a status feature puts in the top place: a card each, the owner's picture over it as the first letter of the name; mine is the invitation to add one
      void fillStrip() => Places.register(
            feedTopStripPlace,
            PlaceEntry(id: 'strip', feature: 'status', data: {
              'builder': (BuildContext c, Map<String, Object?> a) => AppStatusStrip(items: [
                    AppStatusItem(avatar: null, personName: 'Sara', name: rtl ? 'حالتي' : 'My status', state: AppRingState.unseen, canAdd: true),
                    for (final (i, n) in (rtl ? ['نور', 'كريم', 'منى', 'ياسين'] : ['Noura', 'Karim', 'Mona', 'Yassin']).indexed)
                      AppStatusItem(cover: ColoredBox(color: [const Color(0xFF3B3FA8), const Color(0xFF7CC8E6), const Color(0xFFF6D77B), const Color(0xFFF7A072)][i]), avatar: null, personName: n, name: n, state: n == 'Yassin' || n == 'ياسين' ? AppRingState.seen : AppRingState.unseen)
                  ]),
            }),
          );

      testWidgets('home, every part ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moments/feed'] = feedAnswer(moments);
        fillStrip();
        await drawNew(t, 'home', () async {
          await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
          enterMomentTab();
        });
      });

      testWidgets('feed, double tap like ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moments/feed'] = feedAnswer([moments.first]);
        answers['POST /moment/5/like'] = envelope(null, message: 'Success');
        await t.runAsync(() async {
          final box = await Hive.openBox(KeysManager.USER_BOX);
          await box.put(KeysManager.LANG_CODE_KEY, rtl ? 'ar' : 'en');
        });
        load(rtl);
        await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
        enterMomentTab();
        load(rtl);
        await settle(t);
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
        await t.pump();
        final media = find.byKey(const ValueKey('feed_post_media'));
        await t.tap(media);
        await t.pump(const Duration(milliseconds: 50));
        await t.tap(media);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await shot(t, '${rtl ? 'ar' : 'en'}-${dark ? 'dark' : 'light'}-feed');
        await t.pump(const Duration(seconds: 2));
      });

      testWidgets('feed with no feature on top ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moments/feed'] = feedAnswer(moments);
        await drawNew(t, 'nooptional', () async {
          await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
          enterMomentTab();
        });
      });

      testWidgets('feed, loading ($tag)', (t) async {
        if (!enabled) return;
        hold.add('GET /moments/feed');
        fillStrip();
        await drawNew(t, 'loading', () async {
          await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
          enterMomentTab();
        });
      });

      testWidgets('feed, empty ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moments/feed'] = feedAnswer(<Object?>[]);
        fillStrip();
        await drawNew(t, 'empty', () async {
          await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
          enterMomentTab();
        });
      });

      testWidgets('search results ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moments/feed'] = feedAnswer(moments);
        answers['GET /moments/search?q=morning&page=1'] = searchAnswer(moments, total: 3);
        await drawNew(t, 'results', () async {
          await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
          enterMomentTab();
          await settle(t);
          await t.tap(find.byKey(const ValueKey('moment_search_entry')));
          await t.pumpAndSettle();
          await t.enterText(find.byType(TextField), 'morning');
          await t.pump(MomentSearchScreen.pause);
        });
      });

      testWidgets('search, no results ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moments/feed'] = feedAnswer(moments);
        answers['GET /moments/search?q=zzz&page=1'] = searchAnswer(<Object?>[], total: 0);
        await drawNew(t, 'nores', () async {
          await pumpWalk(t, const MomentPage(), dark: dark, rtl: rtl, arabic: arabic);
          enterMomentTab();
          await settle(t);
          await t.tap(find.byKey(const ValueKey('moment_search_entry')));
          await t.pumpAndSettle();
          await t.enterText(find.byType(TextField), 'zzz');
          await t.pump(MomentSearchScreen.pause);
        });
      });

      testWidgets('one moment with comments ($tag)', (t) async {
        if (!enabled) return;
        await draw(t, 'content', () async {
          await openContent(t, authorUid: '7654321', dark: dark, rtl: rtl, arabic: arabic);
        }, dark: dark, rtl: rtl);
      });

      testWidgets('one moment, no comments, no gifts feature ($tag)', (t) async {
        if (!enabled) return;
        await draw(t, 'content_empty', () async {
          await openContent(t, authorUid: '7654321', dark: dark, rtl: rtl, noComments: true, arabic: arabic);
        }, dark: dark, rtl: rtl);
      });

      testWidgets('composer, empty ($tag)', (t) async {
        if (!enabled) return;
        await draw(t, 'compose_empty', () async {
          di<MomentBloc>().add(const InitializeFormEvent());
          await pumpWalk(t, const AddMomentScreen(), dark: dark, rtl: rtl, arabic: arabic);
        }, dark: dark, rtl: rtl);
      });

      testWidgets('composer, typed ($tag)', (t) async {
        if (!enabled) return;
        await draw(t, 'compose_typed', () async {
          di<MomentBloc>().add(const InitializeFormEvent());
          await pumpWalk(t, const AddMomentScreen(), dark: dark, rtl: rtl, arabic: arabic);
          await t.enterText(find.byType(TextField).first, 'A day at the sea');
        }, dark: dark, rtl: rtl);
      });

      testWidgets('gift rank ($tag)', (t) async {
        if (!enabled) return;
        await draw(t, 'gift_rank', () async {
          await pumpWalk(
            t,
            GiftRankScreen(
              args: GiftRankArguments(topIndexes: 1, momentGiftList: [
                MomentGiftModel.fromJson({'id': 9, 'uid': '7654321', 'name': 'Omar', 'image': '', 'level': {'receiver_per': 1.0, 'exp_sender': 1, 'receiver_rem': 0.0}, 'total_num_gift': 4}),
                MomentGiftModel.fromJson({'id': 10, 'uid': '1', 'name': 'Lina', 'image': '', 'level': <String, Object?>{}, 'total_num_gift': 2}),
              ]),
            ),
            dark: dark,
            rtl: rtl,
            arabic: arabic,
          );
        }, dark: dark, rtl: rtl);
      });

      testWidgets('profile tab, no moments ($tag)', (t) async {
        if (!enabled) return;
        answers['GET /moment'] = <Object?>[];
        await draw(t, 'profile_tab_empty', () async {
          await pumpWalk(t, Scaffold(body: ProfileMomentsTab(userId: '9', momentBloc: di<MomentBloc>())), dark: dark, rtl: rtl, arabic: arabic);
        }, dark: dark, rtl: rtl);
      });
    }
  }
}
