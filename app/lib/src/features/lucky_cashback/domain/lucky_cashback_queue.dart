import 'dart:collection';

/// The line the big pictures (the ball of a multiplier win) wait in: one is on screen at a time, each for its full animation.
///
/// A sender on a hot streak, or a full room, can win faster than a picture plays. The line keeps at most [capacity] waiting; past
/// that the SMALLEST waiting win gives its place to a bigger one, so the win worth seeing is never the one dropped.
class LuckyCashbackQueue<T> {
  LuckyCashbackQueue({required this.weight, this.capacity = 6});

  /// How much a picture is worth showing (the coins won).
  final int Function(T item) weight;
  final int capacity;

  final Queue<T> _waiting = Queue<T>();
  T? _current;

  /// The picture on screen; null when the line is idle.
  T? get current => _current;

  int get waiting => _waiting.length;

  /// Adds [item]. Returns true when it went on screen at once (the caller redraws).
  bool add(T item) {
    if (_current == null) {
      _current = item;
      return true;
    }
    if (_waiting.length >= capacity) {
      final smallest = _waiting.reduce((a, b) => weight(a) <= weight(b) ? a : b);
      if (weight(item) <= weight(smallest)) return false;
      _waiting.remove(smallest);
    }
    _waiting.addLast(item);
    return false;
  }

  /// The picture on screen finished: the next one (or nothing) takes its place.
  T? next() {
    _current = _waiting.isEmpty ? null : _waiting.removeFirst();
    return _current;
  }

  void clear() {
    _waiting.clear();
    _current = null;
  }
}
