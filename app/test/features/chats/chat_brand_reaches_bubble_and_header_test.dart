import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/ui.dart';

import '../../core/ui/conversation_kit_helpers.dart';

const _violet = Color(0xFF6D28D9);

Color? _fillOf(WidgetTester tester, Finder inside) =>
    tester.widgetList<Material>(find.descendant(of: inside, matching: find.byType(Material))).map((m) => m.color).whereType<Color>().firstOrNull;

void main() {
  forEveryLook('the bubble of mine takes the brand accent and the bubble of the other side does not', (tester, look) async {
    await tester.pumpWidget(kitHost(const Column(children: [
      AppMessageShell(mine: true, time: '10:00', status: AppMessageStatus.read, child: Text('mine')),
      AppMessageShell(mine: false, time: '10:01', child: Text('theirs')),
    ])));

    final shells = find.byType(AppMessageShell);
    final mine = _fillOf(tester, shells.at(0));
    final theirs = _fillOf(tester, shells.at(1));

    expect(mine, AppRole.accent);
    expect(theirs, AppRole.surfaceSunken);
    if (look == 'purple') {
      expect(mine, _violet);
      expect(theirs, isNot(_violet));
    } else {
      expect(mine, isNot(_violet));
    }
  });

  forEveryLook('the conversation header is painted by the bar role, which is the brand header colour', (tester, look) async {
    await tester.pumpWidget(kitHost(
      Scaffold(appBar: AppConversationHeader(title: 'Sara', subtitle: 'online', onTap: () {}), body: const SizedBox()),
      scaffold: false,
    ));

    final bar = tester.widget<AppBar>(find.byType(AppBar));
    expect(bar.backgroundColor, AppRole.bar);
    if (look == 'purple') {
      expect(AppRole.bar, _violet);
      expect(AppRole.onBar.computeLuminance(), greaterThan(0.5), reason: 'white ink on the violet bar');
    } else {
      expect(AppRole.bar, isNot(_violet));
    }
    expect(contrast(AppRole.bar, AppRole.onBar), greaterThan(4.5), reason: 'the title can be read on the bar');
  });
}
