// the country chip of a profile printed the English name (Australia) for an Arabic reader, and the picker listed the
// countries newest first, so "آيسلندا" came before "أذربيجان". The list is A to Z by the name in the person's language.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/personal_data/country_name_order.dart';

void main() {
  test('Arabic names are A to Z with hamza and madda alefs counted as an alef', () {
    final names = ['مصر', 'آيسلندا', 'أذربيجان', 'ألمانيا', 'إسبانيا', 'السعودية'];
    final sorted = sortedByCountryName(names, (n) => n);
    expect(sorted, ['أذربيجان', 'إسبانيا', 'السعودية', 'ألمانيا', 'آيسلندا', 'مصر']);
  });

  test('Latin names ignore accents and case, and the input list is untouched', () {
    final names = ['Zimbabwe', 'Åland Islands', 'albania', 'Côte d\'Ivoire', 'Bahrain'];
    final sorted = sortedByCountryName(names, (n) => n);
    expect(sorted, ['Åland Islands', 'albania', 'Bahrain', 'Côte d\'Ivoire', 'Zimbabwe']);
    expect(names.first, 'Zimbabwe');
  });
}
