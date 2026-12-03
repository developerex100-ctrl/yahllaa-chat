import 'dart:async';
import 'dart:convert';

import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/base/theme_images.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/themes/themes_resume_refresh.dart';

/// The active theme: the config answer's `theme` ({id, name, looks: {point: look}, version}) becomes the base's choice of looks
/// ([Look.apply]), and the last choice is kept on the phone so the first frame of the next start already draws it (no flash of
/// the defaults, and offline works).
///
/// An answer that has no `theme` (a server from before themes) keeps what the phone has. An answer with an empty `looks` is a
/// real "no theme": every page draws its default. With this feature's server switch closed nothing is chosen at all.
abstract final class ThemesLooksSync {
  static const String payloadKey = 'theme';
  static const String _stored = 'app_theme_looks';
  static const String _storedImages = 'app_theme_images';

  /// Tests turn the device storage off.
  @visibleForTesting
  static bool keepOnDevice = true;

  /// Called once by the module.
  static void listen() {
    Look.isOpen = () => AppFeatures.isEnabled('themes');
    Look.refreshGate();
    PayloadKeys.listen(payloadKey, apply, restore: restore, owner: 'themes');
  }

  static void apply(dynamic value) {
    // the answer is parsed before the server's switch table is applied: ask the gate again once that has been
    scheduleMicrotask(Look.refreshGate);
    if (value is! Map) return;
    ThemesResumeRefresh.markAsked();
    final looks = _looksOf(value['looks']);
    Look.apply(looks);
    // the table of features arrives after this answer is parsed (same as the gate above): a look whose feature is not there goes once it has
    scheduleMicrotask(() => _dropUnavailable(looks));
    // the pictures of the theme come and go with it: an answer without them (an older server, or a theme with none) leaves the pages with none
    ThemeImages.apply(value['images']);
    if (keepOnDevice) {
      HiveManager().saveData(KeysManager.USER_BOX, _stored, jsonEncode(looks));
      HiveManager().saveData(KeysManager.USER_BOX, _storedImages, jsonEncode(value['images'] is Map ? value['images'] : const <String, Object?>{}));
    }
  }

  /// Takes out of the choice the looks whose feature is not installed and open (`requiresFeatures` of their registration, [Look.requiresOf]), so the page draws its default, and keeps the rest on the phone.
  static void _dropUnavailable(Map<String, String> looks) {
    // a newer answer already replaced this one: it has its own check
    if (!mapEquals(Look.chosen.value, looks)) return;
    final kept = {
      for (final e in looks.entries)
        if (_available(e.key, e.value)) e.key: e.value,
    };
    if (kept.length == looks.length) return;
    Look.apply(kept);
    if (keepOnDevice) HiveManager().saveData(KeysManager.USER_BOX, _stored, jsonEncode(kept));
  }

  static bool _available(String point, String look) => Look.requiresOf(look, point: point).every((feature) => AppFeatures.isInstalledAndOpen(feature));

  /// Cold start: the choice of the last answer.
  static void restore() {
    if (!keepOnDevice) return;
    try {
      final raw = HiveManager().getData<String>(KeysManager.USER_BOX, _stored);
      if (raw == null || raw.isEmpty) return;
      // the table of features is not kept on the phone: here it is known only when the modules register again (a logout), and then a feature the server closed takes its look out at once;
      // on a cold start it is empty and the choice kept (already without the looks the last answer closed) stands until the answer comes and [apply] checks it
      Look.apply(_looksOf(jsonDecode(raw), stillOpen: _notClosed));
      final images = HiveManager().getData<String>(KeysManager.USER_BOX, _storedImages);
      if (images != null && images.isNotEmpty) ThemeImages.apply(jsonDecode(images));
    } catch (_) {
      // a damaged value is no choice: the pages draw their defaults
    }
  }

  /// Only text pairs count; an empty list is how an empty object arrives from some servers.
  static Map<String, String> _looksOf(dynamic raw, {bool Function(String point, String look)? stillOpen}) {
    if (raw is! Map) return const <String, String>{};
    return {
      for (final e in raw.entries)
        if (e.key is String && e.value is String && (stillOpen?.call(e.key as String, e.value as String) ?? true)) e.key as String: e.value as String,
    };
  }

  /// A look is kept unless the server's table says, with a row, that the feature it needs is closed.
  static bool _notClosed(String point, String look) => Look.requiresOf(look, point: point).every(AppFeatures.isEnabled);
}
