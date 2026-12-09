/// What the panel set for the lucky cashback, as the app needs it: the multipliers it may draw and how long a combo stays open.
/// Delivered under `lucky_cashback` on the app-check (and by `lucky-cashback/config`); until then the defaults below are in effect,
/// which are the server's own defaults.
class LuckyCashbackConfig {
  const LuckyCashbackConfig._();

  static bool enabled = true;

  /// The multipliers a send may hit, smallest first.
  static List<int> multipliers = const [3, 5, 10, 20, 50, 100, 200, 500, 1000];

  /// How long the "keep giving" button stays after the last tap. Never below [_sessionFloor].
  static Duration comboSession = const Duration(seconds: 3);

  static const Duration _sessionFloor = Duration(seconds: 1);

  /// How often the taps gathered so far leave as ONE request. Not a setting: it is what keeps a fast tapper from sending one
  /// request per tap.
  static const Duration flushInterval = Duration(seconds: 1);

  /// The kind of place the server charges a send to when the place names none (`place` of the send). It must be the word the
  /// place's server feature registered (`gift_place.<kind>`).
  static String defaultPlace = 'room';

  /// Anything other than the expected shape leaves what is in effect untouched.
  static void applyFromJson(dynamic json) {
    if (json is! Map) return;
    final on = json['enabled'];
    if (on is bool) enabled = on;

    final list = json['multipliers'];
    if (list is List) {
      final parsed = [
        for (final m in list)
          if (m is num && m >= 2) m.toInt()
      ]..sort();
      if (parsed.isNotEmpty) multipliers = List.unmodifiable(parsed);
    }

    final ms = json['combo_session_ms'];
    if (ms is num && ms >= _sessionFloor.inMilliseconds) {
      comboSession = Duration(milliseconds: ms.toInt());
    }

    final place = json['default_place'];
    if (place is String && place.isNotEmpty) defaultPlace = place;
  }

  /// 0.0 for the smallest multiplier, 1.0 for the biggest: how grand a win is drawn (the colour and size of the ball).
  static double grandeur(int multiplier) {
    if (multipliers.length < 2 || multiplier <= multipliers.first) return 0;
    if (multiplier >= multipliers.last) return 1;
    final at = multipliers.lastIndexWhere((m) => m <= multiplier);
    return at / (multipliers.length - 1);
  }
}
