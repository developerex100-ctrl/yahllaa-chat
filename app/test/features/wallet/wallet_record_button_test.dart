import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/presentation/components/wallet_record_button.dart';
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';
import 'package:general/src/features/wallet/presentation/view/components/coins_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/presentation/coin_icon.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';
import 'package:general/src/features/wallet/wallet_slots.dart';

import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show myStore;

/// The coin record has one door in the wallet: the "Record" button of the coins card, a tonal button that reads as a button (Khaled 2026-11-21:
/// the accent's soft fill, a history mark and the word, 36 dp tall in a 48 dp tap area, the ink at 4.5:1 or more on the fill in every identity
/// and look). The bill history it replaces is gone from the app (owner 2026-11-21): nothing registers or draws it.
///
/// With WALLET_SHOTS_DIR set, the card is also written at 360 wide (record-<lang>-<look>-<figure>.png) for the design review; Arabic reads the
/// server's words from WALLET_I18N_ROOT.
void main() {
  final shots = Platform.environment['WALLET_SHOTS_DIR'];
  final i18nRoot = Platform.environment['WALLET_I18N_ROOT'];

  setUpAll(() async {
    await loadWalkFonts();
    if (i18nRoot != null && i18nRoot.isNotEmpty) {
      Map<String, dynamic> read(String path) => jsonDecode(File('$i18nRoot/$path').readAsStringSync()) as Map<String, dynamic>;
      walkArabic = {...read('database/i18n/app/ar.json'), ...read('Modules/Wallet/Resources/i18n/app/ar.json')};
    } else {
      walkArabic = {'Record': 'السجل', 'My Coins': 'الكوينز', 'Wallet': 'المحفظة', 'Recharge': 'إعادة الشحن'};
    }
  });
  tearDownAll(() => walkArabic = null);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  String recordWord(bool rtl) => rtl ? (walkArabic!['Record'] as String) : 'Record';

  /// The tap target around the word: the nearest ink well above it.
  Finder tapArea(bool rtl) => find.ancestor(of: find.text(recordWord(rtl)), matching: find.byType(InkWell)).first;

  /// The painted button: the nearest decorated box above the word.
  Decoration fillOf(WidgetTester tester, bool rtl) =>
      tester
          .widgetList<Container>(find.ancestor(of: find.text(recordWord(rtl)), matching: find.byType(Container)))
          .firstWhere((c) => c.decoration != null)
          .decoration!;

  for (final id in walletIdentities) {
    for (final dark in [false, true]) {
      final look = '$id ${dark ? 'dark' : 'light'}';

      testWidgets('$look: the record button is tonal, a history mark and the word in an ink that reads on its fill, in a 48 dp tap area', (tester) async {
        installIdentity(id);
        answers['GET /my-store'] = myStore();
        await pumpWalk(tester, const CoinsScreen(), dark: dark, ratio: 1);
        await settle(tester);
        expect(tester.takeException(), isNull);

        final decoration = fillOf(tester, false);
        expect(decoration, isA<ShapeDecoration>());
        final fill = (decoration as ShapeDecoration).color!;
        expect(fill, AppRole.accentSoft, reason: "the kit's soft accent, not a grey at 10%");
        expect(decoration.shape, isA<StadiumBorder>());

        final history = find.descendant(of: tapArea(false), matching: find.byIcon(Icons.history));
        expect(history, findsOneWidget, reason: 'the history mark before the word');
        expect(find.byType(ForwardChevron), findsNothing);

        final onCard = Color.alphaBlend(fill, ColorManager.surfaceCardColor);
        final ink = tester.widget<Text>(find.text('Record')).style!.color!;
        expect(tester.widget<Icon>(history).color, ink, reason: 'the mark and the word are one ink');
        expect(ColorManager.contrastRatio(ink, onCard), greaterThanOrEqualTo(4.5), reason: 'the word reads on the fill it sits on');

        expect(tester.getSize(tapArea(false)).height, greaterThanOrEqualTo(kMinInteractiveDimension));
        final painted = find.ancestor(of: find.text('Record'), matching: find.byType(Container)).first;
        expect(tester.getSize(painted).height, 36);
      });
    }
  }

  testWidgets('the record button says what it is to a screen reader and on a long press, and opens the coin record', (tester) async {
    final semantics = tester.ensureSemantics();
    answers['GET /my-store'] = myStore();
    answers['GET /coins-log?page=1'] = pagedEnvelope(<Object?>[]);
    await pumpWalk(tester, const CoinsScreen(), ratio: 1);
    await settle(tester);

    expect(find.bySemanticsLabel('Record'), findsOneWidget);
    expect(find.byTooltip('Record'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.history));
    await tester.pump();
    await settle(tester);
    expect(find.byType(CoinsLogScreen), findsOneWidget);
    expect(sent.map((s) => s.toString()), contains('GET /coins-log?page=1'));
    semantics.dispose();
  });

  const figures = {'1500': '1500', '9e15': '9000000000000000'};
  for (final width in [320.0, 360.0, 390.0]) {
    for (final rtl in [false, true]) {
      for (final entry in figures.entries) {
        final mode = '${width.toInt()} wide, ${rtl ? 'Arabic' : 'English'}, ${entry.key}, text x1.3';

        testWidgets('$mode: the card does not overflow and the button never covers the balance', (tester) async {
          answers['GET /my-store'] = myStore(coins: entry.value);
          await pumpWalk(tester, const CoinsScreen(), rtl: rtl, ratio: 1, textScale: 1.3);
          tester.view.physicalSize = Size(width, 800);
          await settle(tester);
          expect(tester.takeException(), isNull);

          final figure = find.text(AppNum.adaptive(entry.value, floor: true));
          expect(figure, findsOneWidget);
          final button = tester.getRect(tapArea(rtl));
          expect(button.overlaps(tester.getRect(figure)), isFalse, reason: 'the balance is on its own row under the button');
          expect(button.right <= width && button.left >= 0, isTrue, reason: 'the button stays on the screen');
        });
      }
    }
  }

  for (final width in [320.0, 360.0, 390.0]) {
    for (final rtl in [false, true]) {
      testWidgets('${width.toInt()} wide, ${rtl ? 'Arabic' : 'English'}: the coins card is centred, the same margin on both sides', (tester) async {
        answers['GET /my-store'] = myStore();
        await pumpWalk(tester, const CoinsScreen(), rtl: rtl, ratio: 1);
        tester.view.physicalSize = Size(width, 800);
        await settle(tester);
        expect(tester.takeException(), isNull);

        final card = find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final d = w.decoration;
          return d is BoxDecoration && d.color == ColorManager.surfaceCardColor && d.border != null;
        });
        expect(card, findsOneWidget);
        final box = tester.getRect(find.descendant(of: card, matching: find.byType(DecoratedBox)).first);
        final start = box.left;
        final end = width - box.right;
        expect((start - end).abs(), lessThan(0.5), reason: 'start $start, end $end: the card sits in the middle');
        expect(start, inInclusiveRange(8.0, 24.0), reason: 'a margin, not the screen edge and not a fixed width');
      });
    }
  }

  for (final width in [320.0, 360.0, 390.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        '${width.toInt()} wide, ${rtl ? 'Arabic' : 'English'}: the recharge header starts where the card text does, the list where the card edge does',
        (tester) async {
          answers['GET /my-store'] = myStore();
          await pumpWalk(tester, const CoinsScreen(), rtl: rtl, ratio: 1);
          tester.view.physicalSize = Size(width, 800);
          await settle(tester);
          expect(tester.takeException(), isNull);

          String word(String key) => rtl ? (walkArabic![key] as String) : key;
          double start(Rect r) => rtl ? width - r.right : r.left;

          final card = find.byWidgetPredicate((w) {
            if (w is! Container) return false;
            final d = w.decoration;
            return d is BoxDecoration && d.color == ColorManager.surfaceCardColor && d.border != null;
          });
          final cardBox = tester.getRect(find.descendant(of: card, matching: find.byType(DecoratedBox)).first);
          final cardTitle = tester.getRect(find.descendant(of: card, matching: find.text(word('My Coins'))));
          final header = tester.getRect(find.text(word('Recharge')));
          expect((start(header) - start(cardTitle)).abs(), lessThan(0.5), reason: 'header ${start(header)}, card text ${start(cardTitle)}');

          final list = find.descendant(of: find.byType(CoinsView), matching: find.byType(ListView));
          final pad = (tester.widget<ListView>(list).padding!).resolve(rtl ? TextDirection.rtl : TextDirection.ltr);
          final listRect = tester.getRect(list);
          final listStart = rtl ? width - (listRect.right - pad.right) : listRect.left + pad.left;
          expect((listStart - start(cardBox)).abs(), lessThan(0.5), reason: 'list $listStart, card edge ${start(cardBox)}');
        },
      );
    }
  }

  testWidgets('a long translation of the card title at 320 wide and text x1.3 wraps beside the button, it never pushes it off the card', (tester) async {
    final before = walkEnglish;
    walkEnglish = {'My Coins': 'The coins you hold in this wallet right now'};
    addTearDown(() => walkEnglish = before);
    answers['GET /my-store'] = myStore();
    await pumpWalk(tester, const CoinsScreen(), ratio: 1, textScale: 1.3);
    tester.view.physicalSize = const Size(320, 800);
    await settle(tester);
    expect(tester.takeException(), isNull, reason: 'the title gives way to the button');
    final button = tester.getRect(tapArea(false));
    expect(button.right, lessThanOrEqualTo(320));
    final title = find.text('The coins you hold in this wallet right now').last;
    expect(tester.getRect(title).overlaps(button), isFalse);
  });

  if (shots != null && shots.isNotEmpty) {
    for (final rtl in [false, true]) {
      for (final dark in [false, true]) {
        for (final entry in figures.entries) {
          final name = 'record-${rtl ? 'ar' : 'en'}-${dark ? 'dark' : 'light'}-${entry.key}';
          testWidgets('shot $name', (tester) async {
            await withPhoneShadows(() async {
              installIdentity('default');
              // a stand-in for the gateways' packages (their own shots are test/features/payment_gateways/gateway_packages_shots_test.dart): two
              // full-width cards, so the shot shows the list's edge against the coins card's
              Places.register(
                walletCoinSectionPlace,
                PlaceEntry(
                  id: 'sample',
                  data: {
                    'builder':
                        (BuildContext context) => Column(
                          children: [
                            for (final price in ['0.99', '4.99'])
                              AppCard(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Row(children: [CoinIcon(size: 24), const SizedBox(width: 8), Expanded(child: Text('Google Play')), Text('\$$price')]),
                              ),
                          ],
                        ),
                  },
                ),
              );
              answers['GET /my-store'] = myStore(coins: entry.value);
              await pumpWalk(tester, const CoinsScreen(), dark: dark, rtl: rtl);
              tester.view.physicalSize = const Size(360, 800) * walkRatio;
              await settle(tester);
              final context = tester.element(find.byType(Scaffold).first);
              await tester.runAsync(
                () => Future.wait([
                  for (final asset in [WalletAssets.coin, WalletAssets.refreshIcon]) precacheImage(AssetImage(asset), context),
                ]),
              );
              await tester.pump();
              expect(tester.takeException(), isNull);
              await writePng(tester, await capture(tester), shots, name);
            });
          });
        }
      }
    }
  }

  test('a buyer accent that does not read on its own soft fill gives way to the text ink', () {
    const fill = Color(0xFFE8F0FF);
    const pale = Color(0xFF8FB0FF);
    const deep = Color(0xFF0B3D91);
    const text = Color(0xFF111111);
    expect(ColorManager.contrastRatio(pale, fill), lessThan(4.5));
    expect(WalletRecordButton.inkOn(fill, accent: pale, text: text), text);
    expect(WalletRecordButton.inkOn(fill, accent: deep, text: text), deep);
  });

  test('the bill history is gone: no folder, no module, no place, no asset', () {
    expect(Directory('lib/src/features/bill_history').existsSync(), isFalse);
    expect(File('lib/src/app_modules.dart').readAsStringSync(), isNot(contains('BillHistory')));
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('bill_history')));
    final registers = RegExp(r'''Places\.register\(\s*['"]bill\.history['"]''');
    final strays = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        if (registers.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(strays, isEmpty, reason: 'nothing may answer the bill history place: the charge agency hides its icon until it has its own record');
  });
}
