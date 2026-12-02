import 'package:flutter/foundation.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';

/// The tests' handle on the `strip.queue` place that gifts fill in the app.
abstract final class StripQueue {
  const StripQueue._();

  static bool get available => PlaceActions.available('strip.queue');

  static void provide({
    required void Function(Map<String, dynamic> banner, String kind) enqueue,
    void Function()? dismissCurrent,
    ValueListenable<Map<String, dynamic>?>? current,
  }) {
    clear();
    Places.register(
      'strip.queue',
      PlaceEntry(id: 'test', data: {
        'enqueue': enqueue,
        'dismiss': dismissCurrent ?? () {},
        if (current != null) 'listenable': current,
      }),
    );
  }

  static void clear() => Places.clear();

  static void enqueue(Map<String, dynamic> banner, String kind) =>
      Places.read<void Function(Map<String, dynamic>, String)>('strip.queue', 'enqueue')
          ?.call(banner, kind);

  static void dismissCurrent() =>
      Places.read<void Function()>('strip.queue', 'dismiss')?.call();

  static ValueListenable<Map<String, dynamic>?> get current =>
      PlaceActions.watch<Map<String, dynamic>?>('strip.queue', null);
}
