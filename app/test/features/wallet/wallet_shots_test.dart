// Not a regression test: a SCREENSHOT TOOL for the wallet's screens, drawn the way the owner's phone draws them: the app's theme (`AppLook`, as
// `app.dart` builds it), its design size and text scaling (400x900) on a 400x900 frame at a 2.75 pixel ratio, the app's font and the icon
// font, soft shadows, and the spend dialog opened through `SpendGuard` (so it is the dialog `AppDialog.open` shows, over its curtain).
// Each picture is a whole frame: <identity>_<language>_<look>_<screen>.png.
//
// It does nothing unless WALLET_SHOTS_DIR (where the PNGs go) is set. Optional:
//   WALLET_SHOTS_IDS    identities to draw, comma separated (default: default,red,yellow_cream; test/features/wallet/identities/<id>.json)
//   WALLET_SHOTS_LANGS  languages (default: en,ar); Arabic needs WALLET_I18N_ROOT, a checkout of the server (the words are the server's:
//                       `database/i18n/app/ar.json` and `Modules/Wallet/Resources/i18n/app/ar.json`), because a key drawn as itself
//                       right to left is not a shot of anything
//   WALLET_SHOTS_LOOKS  light,dark (default: both)
//   WALLET_ROLES_DIR    a folder of fresh `<identity>.json` files instead of the ones in the repo
// Every picture is also read for contrast (what `wallet_text_contrast_test.dart` asserts); the readings go to <dir>/contrast-<id>.tsv.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/presentation/view/coins_log_screen.dart';
import 'package:general/src/features/wallet/presentation/view/coins_screen.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';

import 'wallet_text_audit.dart';
import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show logRow, myStore;

/// What the caller of the spend dialog and the server send, in each language: the words that are not the wallet's.
const _sample = {
  'en': (title: 'Send gift', item: 'Rose', gift: 'Rose', recharge: 'Recharge', purchase: 'Store purchase', reward: 'Daily reward'),
  'ar': (title: 'إرسال هدية', item: 'وردة', gift: 'وردة', recharge: 'شحن عملات', purchase: 'شراء من المتجر', reward: 'مكافأة يومية'),
};

/// One screen to draw: the page, and the dialog laid over it when it has one.
class _Screen {
  const _Screen(this.name, {this.record = false, this.dialog, this.recharge});

  final String name;

  /// The page is the coin record, not the wallet.
  final bool record;

  /// The spend dialog: `themed` or `short` (the gift sheet's "not enough coins").
  final String? dialog;

  /// The dialog the web page of a payment ends in: what that page says (its `<pre>` JSON).
  final Map<String, Object?>? recharge;

  bool get hasDialog => dialog != null || recharge != null;
}

const _screens = [
  _Screen('wallet'),
  _Screen('coin_record', record: true),
  _Screen('spend_themed', dialog: 'themed'),
  _Screen('spend_short', dialog: 'short'),
  _Screen('recharge_failed', recharge: {'status': false, 'trx': '5489012'}),
  _Screen('recharge_pending', recharge: {'status': true, 'pending': true, 'trx': '5489013'}),
  _Screen('recharge_done', recharge: {'status': true, 'trx': '5489014'}),
];

List<String> _list(String key, String fallback) => (Platform.environment[key] ?? fallback).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

void main() {
  final out = Platform.environment['WALLET_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  final ids = _list('WALLET_SHOTS_IDS', walletIdentities.join(','));
  final langs = _list('WALLET_SHOTS_LANGS', 'en,ar');
  final looks = _list('WALLET_SHOTS_LOOKS', 'light,dark');
  final rolesDir = Platform.environment['WALLET_ROLES_DIR'];
  final i18nRoot = Platform.environment['WALLET_I18N_ROOT'];

  if (!enabled) {
    test('does nothing unless WALLET_SHOTS_DIR is set', () {});
    return;
  }

  final audit = <String, StringBuffer>{};

  setUpAll(() async {
    final fonts = await loadWalkFonts();
    if (!fonts.icons) throw StateError('the SDK\'s icon font was not found: the arrows would be drawn as squares');
    if (langs.contains('ar')) {
      if (!fonts.arabic) throw StateError('no face with Arabic letters was found (Windows Arial): the Arabic would be empty boxes');
      if (i18nRoot == null || i18nRoot.isEmpty) throw StateError('Arabic shots need WALLET_I18N_ROOT, a checkout of the server');
      Map<String, dynamic> read(String path) => jsonDecode(File('$i18nRoot/$path').readAsStringSync()) as Map<String, dynamic>;
      walkArabic = {...read('database/i18n/app/ar.json'), ...read('Modules/Wallet/Resources/i18n/app/ar.json')};
    }
    if (i18nRoot != null && i18nRoot.isNotEmpty) {
      walkEnglish = jsonDecode(File('$i18nRoot/Modules/Wallet/Resources/i18n/app/en.json').readAsStringSync()) as Map<String, dynamic>;
    }
    Directory(out).createSync(recursive: true);
  });
  setUp(walkSetUp);
  tearDown(walkTearDown);

  tearDownAll(() {
    for (final e in audit.entries) {
      File('$out/contrast-${e.key}.tsv').writeAsStringSync('shot\ttext\tink\tbackground\tcontrast\tx\ty\tw\th\tkind\n${e.value}');
    }
  });

  for (final id in ids) {
    for (final lang in langs) {
      for (final look in looks) {
        for (final screen in _screens) {
          final name = '${id}_${lang}_${look}_${screen.name}';
          testWidgets(name, (tester) async {
            await withPhoneShadows(() async {
              installIdentity(id, dir: rolesDir ?? 'test/features/wallet/identities');
              final words = _sample[lang]!;
              final rtl = lang == 'ar';
              answers['GET /my-store'] = myStore();
              answers['GET /coins-log?page=1'] = pagedEnvelope([
                logRow(4, amount: -1200, title: words.purchase),
                logRow(3, amount: 250, title: words.recharge),
                logRow(2, amount: -40, title: words.gift),
                logRow(1, amount: 50, title: words.reward),
              ]);
              final Widget page = screen.record ? const CoinsLogScreen() : const CoinsScreen();
              await pumpWalk(tester, page, dark: look == 'dark', rtl: rtl);
              await settle(tester);
              if (screen.dialog != null) {
                await openSpendDialog(tester,
                    title: words.title,
                    item: words.item,
                    price: screen.dialog == 'short' ? 2000 : 250,
                    shortfall: screen.dialog == 'short');
              }
              if (screen.recharge != null) await openRechargeResult(tester, screen.recharge!);
              // the pictures decode on real time, not on the test clock: without this the coins are not on the frame yet
              final context = tester.element(find.byType(Scaffold).first);
              await tester.runAsync(() => Future.wait([
                    for (final asset in [WalletAssets.coin, WalletAssets.refreshIcon]) precacheImage(AssetImage(asset), context),
                  ]));
              await tester.pump();
              expect(tester.takeException(), isNull);

              final image = await capture(tester);
              await writePng(tester, image, out, name);
              final readings = await readTexts(tester, image, within: screen.hasDialog ? find.byType(Dialog) : null);
              final rows = audit.putIfAbsent(id, StringBuffer.new);
              for (final r in readings) {
                final b = r.box;
                rows.writeln('$name\t${r.text.replaceAll('\t', ' ')}\t${hexOf(r.ink)}\t${hexOf(r.background)}\t${r.contrast.toStringAsFixed(2)}'
                    '\t${b.left.floor()}\t${b.top.floor()}\t${b.width.ceil()}\t${b.height.ceil()}\t${r.icon ? 'icon' : 'text'}');
              }
              // an Arabic screen with a Latin letter on it has a text nobody translated (or words that never loaded): not a shot to hand over
              if (rtl) {
                final english = [for (final r in readings) if (!r.icon && RegExp('[A-Za-z]').hasMatch(r.text)) r.text];
                expect(english, isEmpty, reason: 'texts of an Arabic screen that are not Arabic: $english');
              }
            });
          });
        }
      }
    }
  }
}
