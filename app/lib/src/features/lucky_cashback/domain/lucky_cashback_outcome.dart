/// A person on a lucky cashback picture: who, what to call them, their photo.
class LuckyCashbackPerson {
  const LuckyCashbackPerson({required this.id, this.name = '', this.image = ''});

  final String id;
  final String name;
  final String image;

  static LuckyCashbackPerson fromJson(Object? json) {
    if (json is! Map) return const LuckyCashbackPerson(id: '');
    return LuckyCashbackPerson(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      image: '${json['image'] ?? ''}',
    );
  }
}

/// The combo a round belongs to, as the server counted it up to that round.
class LuckyCashbackComboTotal {
  const LuckyCashbackComboTotal({
    this.count = 1,
    this.units = 0,
    this.cost = 0,
    this.win = 0,
    this.bestMultiplier = 0,
  });

  /// Sends in the combo so far (the "x3" of the strip).
  final int count;

  /// Gifts in the combo so far.
  final int units;

  /// Coins the sender paid in the combo so far.
  final int cost;

  /// Coins the sender got back in the combo so far.
  final int win;

  final int bestMultiplier;
}

/// What one lucky send did, exactly as the server answered it (`LuckyCashbackRoundService::payload`). The sender's phone gets it as
/// the reply of the send; every other phone in the place gets the same map when the place tells them. The app only draws it: the
/// server alone decides a win.
class LuckyCashbackOutcome {
  const LuckyCashbackOutcome({
    required this.roundId,
    required this.placeId,
    required this.comboId,
    required this.giftId,
    required this.giftName,
    required this.giftImage,
    required this.giftPrice,
    required this.units,
    required this.cost,
    required this.multiplier,
    required this.win,
    required this.baseWin,
    required this.showsBanner,
    required this.sender,
    required this.receivers,
    required this.combo,
    this.balance,
  });

  final int roundId;
  final String placeId;
  final String comboId;
  final String giftId;
  final String giftName;
  final String giftImage;
  final int giftPrice;

  /// Gifts in this send.
  final int units;

  /// Coins this send cost the sender.
  final int cost;

  /// The multiplier this send hit; 0 = none.
  final int multiplier;

  /// Coins the multiplier paid ([multiplier] x [cost]).
  final int win;

  /// The small cashback of a send that hit no multiplier.
  final int baseWin;

  /// Whether the win is big enough for the banner everybody sees.
  final bool showsBanner;

  final LuckyCashbackPerson sender;
  final List<LuckyCashbackPerson> receivers;
  final LuckyCashbackComboTotal combo;

  /// The sender's coins after this send; only the sender's own reply is trusted for it.
  final int? balance;

  /// Every coin this send gave back.
  int get totalWin => win + baseWin;

  bool get hitMultiplier => multiplier > 0 && win > 0;

  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  /// Null when [json] is not a round (a malformed frame draws nothing rather than a zero win).
  static LuckyCashbackOutcome? fromJson(Object? json) {
    if (json is! Map || json['round_id'] == null) return null;
    final gift = json['gift'] is Map ? json['gift'] as Map : const {};
    final combo = json['combo'] is Map ? json['combo'] as Map : const {};
    final receivers = json['receivers'] is List ? json['receivers'] as List : const [];
    return LuckyCashbackOutcome(
      roundId: _int(json['round_id']),
      placeId: '${json['place_id'] ?? ''}',
      comboId: '${json['combo_id'] ?? ''}',
      giftId: '${gift['id'] ?? ''}',
      giftName: '${gift['name'] ?? ''}',
      giftImage: '${gift['img'] ?? ''}',
      giftPrice: _int(gift['price']),
      units: _int(json['num']),
      cost: _int(json['cost']),
      multiplier: _int(json['multiplier']),
      win: _int(json['win']),
      baseWin: _int(json['base_win']),
      showsBanner: json['banner'] == true,
      sender: LuckyCashbackPerson.fromJson(json['sender']),
      receivers: [for (final r in receivers) LuckyCashbackPerson.fromJson(r)],
      combo: LuckyCashbackComboTotal(
        count: _int(combo['count']),
        units: _int(combo['units']),
        cost: _int(combo['cost']),
        win: _int(combo['win']),
        bestMultiplier: _int(combo['best_multiplier']),
      ),
      balance: json['balance'] == null ? null : _int(json['balance']),
    );
  }
}
