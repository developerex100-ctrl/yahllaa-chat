import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/utils/app_lifecycle_signal.dart';
import 'package:general/src/features/themes/themes_looks_sync.dart';

/// The active theme reaches the app in the app-check answer, which the splash asks for once per cold start. A phone that stays open
/// (or only goes to the background) would keep the old look after the panel changed the theme. On every return to the foreground
/// this asks app-check again, at most once per [minGap], and applies only the `theme` of the answer through [ThemesLooksSync.apply]
/// (the same path the splash answer takes, so open screens redraw through `Look.changes`). A failed ask changes nothing.
abstract final class ThemesResumeRefresh {
  /// The least time between two asks.
  static const Duration minGap = Duration(minutes: 5);

  /// The ask: the app-check answer's `theme` (null when it could not be read). Tests replace it.
  @visibleForTesting
  static Future<dynamic> Function() fetchTheme = _fetchFromServer;

  /// The clock, for tests.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  static DateTime? _lastAsk;
  static bool _asking = false;
  static bool _listening = false;

  /// Called once by the module.
  static void listen() {
    if (_listening) return;
    _listening = true;
    AppLifecycleSignal.state.addListener(_onState);
  }

  /// The splash answer counts as an ask: a phone that has just started does not ask again on its first resume.
  static void markAsked() => _lastAsk = now();

  static void _onState() {
    if (AppLifecycleSignal.state.value == AppLifecycleState.resumed) unawaited(refresh());
  }

  /// Asks now unless one was made less than [minGap] ago or the themes switch is closed. Returns whether it asked.
  @visibleForTesting
  static Future<bool> refresh() async {
    if (_asking || !AppFeatures.isEnabled('themes')) return false;
    final last = _lastAsk;
    if (last != null && now().difference(last) < minGap) return false;
    _asking = true;
    _lastAsk = now();
    try {
      final theme = await fetchTheme();
      if (theme is Map) ThemesLooksSync.apply(theme);
      return true;
    } catch (_) {
      // an unreachable server keeps the look the phone has
      _lastAsk = last;
      return false;
    } finally {
      _asking = false;
    }
  }

  static Future<dynamic> _fetchFromServer() async {
    final response = await di<DioFactory>().post(EndPoints.configApp, data: <String, Object?>{
      'version': ConstantsManager.appVersionCode.toString(),
      'version_name': ConstantsManager.appVersionName,
      'OS': ConstantsManager.devicePlatform,
    });
    final data = response.data;
    return data is Map ? data['theme'] : null;
  }

  @visibleForTesting
  static void reset() {
    _lastAsk = null;
    _asking = false;
    fetchTheme = _fetchFromServer;
    now = DateTime.now;
  }
}
