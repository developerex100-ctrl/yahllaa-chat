import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../constants/end_points.dart';

/// In-app update: asks the download page for its version file, offers the new
/// build in a dialog, downloads it with a percentage and hands the finished
/// file to the Android installer.
///
/// The page lives on the owner's own domain (see the download page), so the app
/// never points at GitHub or the Play Store.
class AppUpdateService {
  AppUpdateService._();

  /// The build number this APK was compiled with. The CI passes it as
  /// `--dart-define=APP_BUILD=<run number>`; a local run without it stays 0 and
  /// the check is skipped.
  static const int build = int.fromEnvironment('APP_BUILD', defaultValue: 0);

  /// The switch that removes this feature from a build. The Play Store handles
  /// updates itself and refuses an app that installs packages on its own, so a
  /// Play build is made with `--dart-define=IN_APP_UPDATE=false` and carries no
  /// dialog, no download and no install hand-off.
  static const bool enabled = bool.fromEnvironment('IN_APP_UPDATE', defaultValue: true);

  /// One check per app start: a second one after the user said "later" would
  /// only nag.
  static bool _asked = false;

  /// `https://<host>/api` -> `https://<host>/unduh/version.json`.
  static Uri get feed {
    final base = EndPoints.domainURL.trim();
    final host = base.endsWith('/api')
        ? base.substring(0, base.length - 4)
        : base.endsWith('/')
            ? base.substring(0, base.length - 1)
            : base;
    return Uri.parse('$host/unduh/version.json');
  }

  /// Reads the version file and shows the dialog when the page holds a newer
  /// build. Silent on every failure: an update check must never block the app.
  static Future<void> checkAndPrompt(BuildContext context) async {
    if (!enabled || _asked || build <= 0) return;
    _asked = true;

    final Map<String, dynamic> info;
    try {
      final res = await Dio().getUri<Map<String, dynamic>>(
        feed,
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 8),
          sendTimeout: const Duration(seconds: 8),
          headers: const {'Cache-Control': 'no-cache'},
        ),
      );
      final data = res.data;
      if (data == null) return;
      info = data;
    } catch (_) {
      return;
    }

    final remote = (info['build'] as num?)?.toInt() ?? 0;
    final url = (info['url'] as String?)?.trim() ?? '';
    if (remote <= build || url.isEmpty) return;
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _UpdateDialog(
        notes: (info['notes'] as String?)?.trim() ?? '',
        url: url,
      ),
    );
  }
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.notes, required this.url});

  final String notes;
  final String url;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double? _progress;
  String? _error;

  String get _percent =>
      _progress == null ? '' : '${(_progress! * 100).clamp(0, 100).toStringAsFixed(0)}%';

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
    });

    try {
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/yahllaa-chat-update.apk';

      await Dio().download(
        widget.url,
        path,
        options: Options(
          receiveTimeout: const Duration(minutes: 10),
          followRedirects: true,
        ),
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _progress = total > 0 ? received / total : null;
          });
        },
      );

      if (!mounted) return;
      setState(() => _progress = 1);

      final result = await OpenFilex.open(
        path,
        type: 'application/vnd.android.package-archive',
      );
      if (!mounted) return;
      if (result.type != ResultType.done) {
        setState(() {
          _downloading = false;
          _error = 'Berkas sudah diunduh, tetapi pemasang tidak terbuka. '
              'Izinkan "Instal aplikasi tidak dikenal" untuk Yahllaa Chat, '
              'lalu coba lagi.';
        });
        return;
      }
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Unduhan gagal. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Update terbaru'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.notes.isEmpty
                ? 'Versi baru Yahllaa Chat sudah tersedia. Unduh lalu pasang untuk memakainya.'
                : widget.notes,
            style: theme.textTheme.bodyMedium,
          ),
          if (_downloading) ...[
            const SizedBox(height: 18),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            Text(
              _progress == null ? 'Mengunduh...' : 'Mengunduh $_percent',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
          ],
        ],
      ),
      actions: _downloading
          ? const []
          : [
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Nanti'),
              ),
              FilledButton(
                onPressed: _download,
                child: const Text('Unduh'),
              ),
            ],
    );
  }
}
