import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The screens read the viewer's balances through the wallet's `wallet.balance` place,
// not through the wallet's bloc. The files below still hold the old reading, batch by batch; the
// list only shrinks.
const _stillOnTheBloc = <String>{
};

void main() {
  test('only the wallet and the screens of the batches to come still name the balance bloc', () {
    final bad = <String>[];
    for (final f in Directory('lib/src').listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart') || path.startsWith('lib/src/features/wallet/')) continue;
      if (_stillOnTheBloc.contains(path)) continue;
      if (f.readAsStringSync().contains('MyStoreBloc')) bad.add(path);
    }
    expect(bad, isEmpty);
  });

  test('every file left on the list still names the bloc (the list shrinks as batches land)', () {
    for (final path in _stillOnTheBloc) {
      expect(File(path).readAsStringSync().contains('MyStoreBloc'), isTrue,
          reason: '$path no longer names it: take it off the list');
    }
  });
}
