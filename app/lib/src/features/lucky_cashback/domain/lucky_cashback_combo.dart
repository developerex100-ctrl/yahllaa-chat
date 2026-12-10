import 'dart:async';

/// The taps gathered since the last request, leaving as ONE send: [units] gifts under one [nonce] (the `key` of the request: the
/// server answers a repeat of it once), inside the combo [comboId].
class LuckyCashbackBatch {
  const LuckyCashbackBatch({
    required this.comboId,
    required this.nonce,
    required this.units,
    required this.taps,
  });

  final String comboId;
  final String nonce;
  final int units;
  final int taps;
}

/// The "keep giving" combo of a lucky gift.
///
/// Sending does not wait for the combo to end: every [flushInterval] the taps gathered so far leave as one request, so the gift is
/// already on its way while the sender is still tapping. The combo itself lasts until [session] passes with no new tap; a tap inside
/// it starts the clock again. When it ends, whatever is still gathered is sent first, then [onEnd] runs.
///
/// Nothing is lost and nothing is sent twice: a batch is taken out and the counter is emptied in the same step, before [onSend]
/// runs, so a tap during the send starts the next batch under a new nonce.
class LuckyCashbackCombo {
  LuckyCashbackCombo({
    required this.session,
    required this.flushInterval,
    required this.onSend,
    required this.onEnd,
    required String Function() makeId,
    this.onTick,
  }) : _makeId = makeId;

  /// The length of the session, read at every tap (the panel may change it).
  final Duration Function() session;
  final Duration flushInterval;
  final void Function(LuckyCashbackBatch batch) onSend;
  final void Function() onEnd;

  /// Runs after every tap and every send: the button redraws its count.
  final void Function()? onTick;

  final String Function() _makeId;

  Timer? _end;
  String? _comboId;
  int _pendingUnits = 0;
  int _pendingTaps = 0;
  int _taps = 0;
  int _units = 0;
  DateTime? _lastTap;

  bool get isOpen => _comboId != null;

  /// The combo's id; null when none is open.
  String? get comboId => _comboId;

  /// Taps since the combo opened (the number on the button).
  int get taps => _taps;

  /// Gifts since the combo opened.
  int get units => _units;

  /// When the sender last tapped; the ring of the button drains from here over [session].
  DateTime? get lastTap => _lastTap;

  /// One tap of [picked] gifts. The first tap opens the combo and leaves at once (the sender sees the first gift go without
  /// waiting); the next ones gather until the flush.
  void tap(int picked, {DateTime? now}) {
    if (picked < 1) return;
    _comboId ??= _makeId();
    _units += picked;
    _taps += 1;
    _lastTap = now ?? DateTime.now();

    _end?.cancel();
    _end = Timer(session(), end);

    // One tap leaves on its own, never gathered with the next ones: the round is exactly the gifts
    // of that tap, so a win is the multiplier of those gifts only (10.000 x3 = 30.000), however
    // fast the sender taps. Gathering taps into one send made the bet 4-6 gifts and the win 3x that.
    _pendingUnits = picked;
    _pendingTaps = 1;
    _sendPending();
    onTick?.call();
  }

  void _sendPending() {
    if (_pendingTaps == 0 || _comboId == null) return;
    final batch = LuckyCashbackBatch(
      comboId: _comboId!,
      nonce: _makeId(),
      units: _pendingUnits,
      taps: _pendingTaps,
    );
    _pendingUnits = 0;
    _pendingTaps = 0;
    onSend(batch);
    onTick?.call();
  }

  /// The session passed, or the sheet is closing: what is gathered is sent, never dropped, then the combo is over.
  void end() {
    if (_comboId == null) return;
    _end?.cancel();
    _end = null;
    _sendPending();
    _comboId = null;
    _taps = 0;
    _units = 0;
    _lastTap = null;
    onEnd();
  }

  void dispose() => end();
}
