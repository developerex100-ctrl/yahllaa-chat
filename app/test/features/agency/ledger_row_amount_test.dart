import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_shared_widgets.dart';

/// A wallet log line's dollar amount goes through AppNum (owner 11-19): to the cent in full below 100K, short from it, and cut - a
/// line never shows more money than moved (Taha 11-20).
void main() {
  test('in full to the cent below 100K, short and cut from it', () {
    expect(LedgerRow.formatAmount(12), '12');
    expect(LedgerRow.formatAmount(12.5), '12.5');
    expect(LedgerRow.formatAmount(1250.75), '1,250.75');
    expect(LedgerRow.formatAmount(99999.99), '99,999.99');
    expect(LedgerRow.formatAmount(999999.99), '999.9K');
    expect(LedgerRow.formatAmount(1500000), '1.5M');
  });
}
