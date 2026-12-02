import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show ThemeChoice;
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/chat_stories/presentation/story_look.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/seen_widget.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart' show ConversationShareCard;

import '../../core/ui/conversation_kit_helpers.dart';
import '../../core/ui/identity_roles.dart';

const _dirs = ['chats', 'messages', 'groups', 'channels', 'chat_stories', 'customer_service'];

/// A hard-coded colour or font of the chat family: `Color(0x`, `Color.fromRGBO/fromARGB`, `PinnedColors`, `Colors.x` (but transparent), `TextStyle(` and `fontSize:`.
final _fixed = RegExp(r'Color\(\s*[0-9]|Color\(0x|Color\.from(RGBO|ARGB)|PinnedColors|(^|[^A-Za-z])Colors\.(?!transparent)[a-z]|TextStyle\(|fontSize:');

Iterable<File> _sources() sync* {
  for (final d in _dirs) {
    for (final f in Directory('lib/src/features/$d').listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('.dart')) yield f;
    }
  }
}

void main() {
  test('no file of the chat family holds a fixed colour or font, they all come from the kit roles', () {
    final hits = <String>[];
    for (final f in _sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (_fixed.hasMatch(line)) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('no file of the chat family reads a fixed ColorManager colour', () {
    final fixedNames = RegExp(r'ColorManager\.(white|black|grey|greyTextColor|grey2|greyDark|blue|divider|onDark|blackColor|orange|redAccount|black12|secondaryColor|lightYellow)\b');
    final hits = <String>[];
    for (final f in _sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (fixedNames.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('the status colours stay with their meaning: no success or warning in the chat family, danger only on an error mark and the recording dot', () {
    final status = RegExp(r'AppRole\.(success|warning|danger)\b');
    const meaning = ['failed_send_row.dart', 'support_composer.dart'];
    final hits = <String>[];
    for (final f in _sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final m = status.firstMatch(lines[i]);
        if (m == null || lines[i].trimLeft().startsWith('//')) continue;
        if (m.group(1) == 'danger' && meaning.any(f.path.endsWith)) continue;
        hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('the colour of a status is not decoration: info is read only by the read tick and by the fill a person picks for a text status', () {
    const meaning = ['seen_widget.dart', 'story_look.dart'];
    final hits = <String>[];
    for (final f in _sources()) {
      if (meaning.any(f.path.endsWith)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'AppRole\.info\b').hasMatch(lines[i]) && !lines[i].trimLeft().startsWith('//')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('the brand colour is never read raw as ink or as an edge: a pale brand (yellow, white, pastel) is 1.06-1.43:1 on the page, so text and icons take accentText, an edge takes primaryEdge, a fill takes accent with onAccent on it', () {
    final raw = RegExp(r'ColorManager\.primary\b');
    final hits = <String>[];
    for (final f in _sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (raw.hasMatch(lines[i]) && !lines[i].trimLeft().startsWith('//')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('the ink of a dark-by-design screen is read only where the screen itself is dark: a viewer, a camera, a player and the story screens', () {
    final dark = RegExp(r'AppRole\.fixedDark\w*');
    const screens = [
      'media_preview_screen.dart',
      'message_image_widget.dart',
      'message_video_widget.dart',
      'upload_overlay.dart',
      'admin_message_card.dart',
      'story_compose_screen.dart',
      'story_look.dart',
      'story_reply_card.dart',
      'story_viewer_screen.dart',
    ];
    final hits = <String>[];
    for (final f in _sources()) {
      if (screens.any(f.path.endsWith)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (dark.hasMatch(lines[i]) && !lines[i].trimLeft().startsWith('//')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  forEveryIdentity('every colour the chat family reads as ink, as an edge or as a fill reads on what it is laid on, for the eight identities in both looks (16)', (tester, identity, look) async {
    final where = '($identity, ${look.name})';
    final page = ColorManager.scaffoldBg;
    final card = AppRole.surface;
    for (final (name, under) in [('page', page), ('card', card)]) {
      expect(contrast(AppRole.accentText, under), greaterThanOrEqualTo(4.5), reason: 'accentText (text and icon of the lists, the sheets, the member roles, the pickers) on the $name $where');
      expect(contrast(AppRole.primaryEdge, under), greaterThanOrEqualTo(3), reason: 'primaryEdge (the border of the chosen option) on the $name $where');
      expect(contrast(AppRole.textSecondary, under), greaterThanOrEqualTo(4.5), reason: 'textSecondary (the admin role chip) on the $name $where');
    }
    if (look == ThemeChoice.light && const ['yellow', 'yellow_cream', 'pastel', 'white'].contains(identity)) {
      expect(contrast(AppRole.accent, page), lessThan(3), reason: 'the reason for the roles: the raw brand colour on the page $where');
    }
    expect(contrast(AppRole.onAccent, AppRole.accent), greaterThanOrEqualTo(4.5), reason: 'the ink on a fill: the send disc, the badge of a room, the You chip $where');
    expect(contrast(AppRole.fixedAccent, AppRole.fixedDarkBg), greaterThanOrEqualTo(3), reason: 'the trim handles and the slider on the screens that are dark in both looks $where');
  });

  forEveryLook('the read ticks follow the roles of the look: read = info, the others = the quiet ink', (tester, look) async {
    await tester.pumpWidget(kitHost(const Column(children: [SeenWidget(seen: 'seen'), SeenWidget(seen: 'sent')])));
    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons[0].color, AppRole.info);
    expect(icons[1].color, AppRole.textSecondary);
  });

  forEveryLook('the fill of a text story comes from the roles, so the brand reaches it', (tester, look) async {
    expect(storyBackground('neutral'), AppRole.textSecondary);
    final secondary = ColorManager.role.secondary;
    if (contrast(secondary, AppRole.fixedDarkText) >= 4.5) expect(storyBackground('secondary'), secondary, reason: 'the secondary tile is the secondary of the brand, whatever the info blue is');
  });

  forEveryLook('the names that were the fixed green, amber and red take the brand, stay apart and keep the story ink readable', (tester, look) async {
    final fills = {for (final name in ['success', 'warning', 'danger']) name: storyBackground(name)};
    for (final e in fills.entries) {
      expect([AppRole.success, AppRole.warning, AppRole.danger], isNot(contains(e.value)), reason: '${e.key} is not a status colour');
      expect(contrast(e.value, AppRole.fixedDarkText), greaterThanOrEqualTo(4.5), reason: '${e.key} under $look');
    }
    expect(fills.values.toSet(), hasLength(3), reason: 'different fills under $look, a brand of one colour too (the success is a deeper shade of the secondary)');
  });

  forEveryLook('the tiles of the picker are eight different colours, and the close ones are not too close to tell apart', (tester, look) async {
    final names = ['primary', 'secondary', 'accent', 'success', 'info', 'warning', 'danger', 'neutral'];
    final tiles = [for (final name in names) storyBackground(name == 'primary' ? null : name)];
    for (var i = 0; i < tiles.length; i++) {
      for (var j = i + 1; j < tiles.length; j++) {
        final oneColourBrand = ColorManager.role.primary == ColorManager.role.secondary;
        if (oneColourBrand && const {'primary', 'secondary', 'warning'}.containsAll({names[i], names[j]})) continue;
        final gap = (tiles[i].r - tiles[j].r).abs() + (tiles[i].g - tiles[j].g).abs() + (tiles[i].b - tiles[j].b).abs();
        expect(gap, greaterThan(0.12), reason: '${names[i]} and ${names[j]} look the same under $look');
      }
    }
  });

  forEveryLook('the card inside a message paints from the accent role, so the purple brand reaches it', (tester, look) async {
    await tester.pumpWidget(kitHost(const ConversationShareCard(label: 'Item', icon: Icons.link, title: 'T', hint: 'H', accent: true)));
    final box = tester.widgetList<Container>(find.byType(Container)).map((c) => c.decoration).whereType<BoxDecoration>().firstWhere((d) => d.gradient != null);
    expect((box.gradient! as LinearGradient).colors.first, AppRole.accent);
    if (look == 'purple') expect(AppRole.accent, const Color(0xFF6D28D9));
  });
}
