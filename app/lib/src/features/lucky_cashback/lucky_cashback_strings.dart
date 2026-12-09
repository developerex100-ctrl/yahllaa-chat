/// The few sentences the lucky cashback draws, in the languages the add-on ships (Indonesian, English, Arabic). They live here, not
/// in the base's translation files, so installing the add-on adds no key to the base. [language] is set by the module on start and on
/// every language change; a language that is not here reads English.
class LuckyCashbackStrings {
  const LuckyCashbackStrings._();

  static String language = 'en';

  static const Map<String, Map<String, String>> _texts = {
    'keep_giving': {'id': 'Beri terus', 'en': 'Keep giving', 'ar': 'واصل الإهداء'},
    'times': {'id': 'Kali', 'en': 'Times', 'ar': 'مرة'},
    'won_by_sending': {
      'id': 'Menang {coins} dengan mengirim {gift}',
      'en': 'Won {coins} by sending {gift}',
      'ar': 'ربح {coins} بإرسال {gift}',
    },
    'total_won_line': {
      'id': 'Total memenangkan {coins} melalui pengiriman {count}x{cost} koin',
      'en': 'Won {coins} in total by sending {count}x{cost} coins',
      'ar': 'ربح إجمالًا {coins} بإرسال {count}x{cost} كوينز',
    },
    'closed': {
      'id': 'Lucky gift sedang tidak tersedia.',
      'en': 'Lucky gifts are not available right now.',
      'ar': 'هدايا الحظ غير متاحة الآن.',
    },
    'send_failed': {
      'id': 'Gift gagal dikirim. Coba lagi.',
      'en': 'The gift could not be sent. Try again.',
      'ar': 'تعذّر إرسال الهدية. حاول مرة أخرى.',
    },
  };

  static String of(String key, [Map<String, String> values = const {}]) {
    final row = _texts[key];
    var text = row == null ? key : (row[language] ?? row['en'] ?? key);
    values.forEach((name, value) => text = text.replaceAll('{$name}', value));
    return text;
  }

  /// Coins as the pictures write them: whole, digits only ("15000", "6275000"), as the reference design does.
  static String coins(int value) => value.toString();
}
