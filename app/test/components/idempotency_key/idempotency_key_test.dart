import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/idempotency_key/idempotency_key.dart';

/// a#91 — the app must send a fixed-per-attempt Idempotency-Key header with
/// every purchase/charge request, so the server can tell "same tap retried"
/// from "a genuinely new purchase" and stop double-charging on retry.
void main() {
  group('IdempotencyKey.generate', () {
    test('produces a well-formed UUID v4 string', () {
      final key = IdempotencyKey.generate();

      final uuidV4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        caseSensitive: false,
      );
      expect(uuidV4.hasMatch(key), isTrue,
          reason: 'server-side dedup keys on this value; it must be a real '
              'UUID, not an arbitrary string');
    });

  });

}
