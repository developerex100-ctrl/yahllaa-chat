import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

/// Contract special-id-v1 section 6.5: no place draws the public ID except
/// `PublicIdView`; and section 5: an ID can be letters, so ID search is text.
void main() {
  final libFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !f.path.replaceAll('\\', '/').contains('/public_id/'))
      .where((f) => !f.path.replaceAll('\\', '/').contains('/special_id/presentation/look/'))
      .toList();

  String code(File f) => f
      .readAsLinesSync()
      .where((l) => !l.trimLeft().startsWith('//'))
      .join('\n');

  test('nothing draws the ID line outside PublicIdView', () {
    const forbidden = [
      'StringManager.idWithValue',
      'AssetsManager.copyId',
      'IdWithCopyIcon',
      'SpecialIdPlate',
      'id_with_copy.dart',
      'special_id_plate.dart',
    ];
    final offenders = <String>[];
    for (final f in libFiles) {
      final src = code(f);
      for (final token in forbidden) {
        // The asset / string definitions themselves are not drawing.
        if (f.path.endsWith('asset_manager.dart') ||
            f.path.endsWith('string_manager.dart')) {
          continue;
        }
        if (src.contains(token)) offenders.add('${f.path}: $token');
      }
    }
    expect(offenders, isEmpty);
  });

  test('the ID search fields use the text keyboard and the shared normalizer',
      () {
    const searchFiles = {
      'lib/src/features/agency/presentation/search_agency_screen/view/agency_search.dart':
          'normalizePublicIdQuery',
      'lib/src/features/reels/presentation/share_internal/components/friends_search_bar.dart':
          'normalizePublicIdQuery',
      'lib/src/features/room/presentation/share/components/room_friends_search_bar.dart':
          'normalizePublicIdQuery',
    };
    searchFiles.forEach((path, helper) {
      final src = File(path).readAsStringSync();
      expect(src.contains('TextInputType.number'), isFalse, reason: path);
      expect(src.contains('TextInputType.text'), isTrue, reason: path);
      expect(src.contains(helper), isTrue, reason: path);
    });
  });

  group('normalizePublicIdQuery', () {
    test('uppercases, trims, and turns Arabic and Persian digits into English',
        () {
      expect(normalizePublicIdQuery('  aaa '), 'AAA');
      expect(normalizePublicIdQuery('٧٧'), '77');
      expect(normalizePublicIdQuery('۱۲۳a'), '123A');
      expect(normalizePublicIdQuery('3141592'), '3141592');
    });

    test('the input formatter keeps the field in the same form', () {
      const f = PublicIdInputFormatter();
      final out = f.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: 'a b٧',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(out.text, 'AB7');
      expect(out.selection.baseOffset, lessThanOrEqualTo(out.text.length));
    });
  });
}
