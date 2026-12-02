import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'wallet_text_audit.dart';
import 'wallet_walk_harness.dart';
import 'wallet_walk_test.dart' show myStore;

/// What the app's own server pages shown in a web view say after a payment or an order form (a `<pre>` JSON block): the wallet closes the
/// web page, shows the result in a dialog, and (when coins were bought) asks the server for the balance again. Five results: a payment that
/// failed, is pending or went through, and an order form that was refused or accepted.
void main() {
  setUpAll(loadWalkFonts);
  setUp(walkSetUp);
  tearDown(walkTearDown);

  /// The app (a page of it, the web view laid over it), then the page that tells what happened.
  Future<void> report(WidgetTester tester, Map<String, Object?> result, {bool form = false, bool dark = false}) async {
    await pumpWalk(tester, const Scaffold(body: Text('the app')), dark: dark, ratio: 1);
    await openRechargeResult(tester, result, form: form);
    expect(tester.takeException(), isNull);
  }

  /// The disc behind [icon] in the dialog: what kind of result it is, drawn with the panel's role for that kind (a refusal is the danger red, a
  /// result still on its way the warning colour, a success the success green: never the brand colour, which in a red identity is a red
  /// "success"), and the icon over it in the ink that reads on that fill. The nearest container around the icon that has a fill.
  ({Color? fill, Color? ink}) discOf(WidgetTester tester, IconData icon) {
    final disc = find.ancestor(
      of: find.byIcon(icon),
      matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).color != null),
    );
    return (fill: (tester.widget<Container>(disc.first).decoration! as BoxDecoration).color, ink: tester.widget<Icon>(find.byIcon(icon)).color);
  }

  testWidgets('a payment that failed: the web page closes, the dialog says so with the operation number, the balance is left alone', (tester) async {
    await report(tester, {'status': false, 'trx': 'T-1001'});
    expect(find.text('the web view'), findsNothing);
    expect(find.text('Operation Failed'), findsOneWidget);
    expect(find.text('Operation Number: T-1001'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(discOf(tester, Icons.close).fill, AppRole.danger);
    expect(find.text('OK'), findsOneWidget);
    expect(sent.where((s) => s.path == '/my-store'), isEmpty);
  });

  testWidgets('a payment that is pending: the dialog says it is on hold, the balance is not asked for yet', (tester) async {
    await report(tester, {'status': true, 'pending': true, 'trx': 'T-1002'});
    expect(find.text('the web view'), findsNothing);
    expect(find.text('Payment is pending. Your transaction is temporarily on hold.'), findsOneWidget);
    expect(find.text('Operation Number: T-1002'), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_empty), findsOneWidget);
    expect(discOf(tester, Icons.hourglass_empty), (fill: AppRole.warning, ink: ColorManager.inkOn(AppRole.warning)));
    expect(sent.where((s) => s.path == '/my-store'), isEmpty);
  });

  testWidgets('a payment that went through: the dialog says success with the operation number and the balance is read again', (tester) async {
    answers['GET /my-store'] = myStore();
    await report(tester, {'status': true, 'trx': 'T-1003'});
    expect(find.text('the web view'), findsNothing);
    expect(find.text('Success'), findsOneWidget);
    expect(find.text('Operation Number: T-1003'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(discOf(tester, Icons.check), (fill: AppRole.success, ink: ColorManager.inkOn(AppRole.success)));
    expect(sent.where((s) => s.path == '/my-store'), isNotEmpty, reason: 'the coins that were just bought show in the balance');
  });

  testWidgets('an order form that was refused shows the server\'s own words', (tester) async {
    await report(tester, {'success': false, 'message': 'The card was declined'}, form: true);
    expect(find.text('the web view'), findsNothing);
    expect(find.text('The card was declined'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(discOf(tester, Icons.close).fill, AppRole.danger);
  });

  testWidgets('an order form that was accepted shows the server\'s words and the order number', (tester) async {
    await report(tester, {
      'success': true,
      'message': 'Your order was received',
      'data': {'order_id': 77},
    }, form: true);
    expect(find.text('the web view'), findsNothing);
    expect(find.text('Your order was received'), findsOneWidget);
    expect(find.text('Order ID: 77'), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_empty), findsOneWidget);
    expect(discOf(tester, Icons.hourglass_empty), (fill: AppRole.warning, ink: ColorManager.inkOn(AppRole.warning)));
  });

  // The dialogs read in every identity and look: the disc is a fill (the panel's danger or primary) with its own ink laid over it, the
  // words are the text roles.
  for (final id in walletIdentities) {
    for (final dark in [false, true]) {
      for (final c in [
        (name: 'a failed payment', result: <String, Object?>{'status': false, 'trx': 'T-1'}),
        (name: 'a payment that went through', result: <String, Object?>{'status': true, 'trx': 'T-2'}),
      ]) {
        testWidgets('$id ${dark ? 'dark' : 'light'}: the dialog of ${c.name} reads', (tester) async {
          installIdentity(id);
          answers['GET /my-store'] = myStore();
          await report(tester, c.result, dark: dark);
          final readings = await readTexts(tester, await capture(tester), within: find.byType(Dialog));
          expect(readings.where((t) => t.icon), isNotEmpty, reason: 'the disc\'s icon is read too');
          final weak = readings.where((t) => !t.readable).toList();
          expect(weak, isEmpty, reason: weak.join('\n'));
        });
      }
    }
  }
}
