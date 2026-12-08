import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:get_it/get_it.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/dana_topup_remote.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// A DANA top up answers its link with the amount and the number to pay, so the app can offer the
/// DANA app itself. Chrome will not hand a page over to DANA and opens the DANA page on Play Store
/// instead, so this card is the only place the tap can reach the wallet.
class DanaOrder {
  const DanaOrder({
    required this.page,
    required this.amount,
    required this.number,
    required this.name,
  });

  final Uri page;
  final String amount;
  final String number;
  final String name;

  static DanaOrder? fromLink(Uri link) {
    final amount = link.queryParameters['dana_amount'];
    final number = link.queryParameters['dana_number'];
    if (amount == null || amount.isEmpty || number == null || number.isEmpty) {
      return null;
    }
    final kept = Map<String, String>.from(link.queryParameters)
      ..removeWhere((key, value) => key.startsWith('dana_'));
    return DanaOrder(
      page: link.replace(queryParameters: kept.isEmpty ? null : kept),
      amount: amount,
      number: number,
      name: link.queryParameters['dana_name'] ?? 'DANA',
    );
  }

  /// The page's own QRIS, with this order's amount already inside the code. The card draws it so
  /// the buyer can screenshot the sheet and upload the picture in DANA instead of typing anything.
  Uri get qrUri => page.replace(
        path: '${page.path.replaceAll(RegExp(r'/+$'), '')}/qr',
        queryParameters: const {},
      );

  String get rupiah {
    final digits = amount.replaceAll(RegExp(r'[^0-9]'), '');
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return 'Rp $buffer';
  }
}

Future<void> showDanaOrderSheet(BuildContext context, DanaOrder order) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => _DanaOrderBody(order: order),
  );
}

class _DanaOrderBody extends StatefulWidget {
  const _DanaOrderBody({required this.order});

  final DanaOrder order;

  @override
  State<_DanaOrderBody> createState() => _DanaOrderBodyState();
}

class _DanaOrderBodyState extends State<_DanaOrderBody> {
  String? _payload;
  bool _failed = false;

  DanaOrder get order => widget.order;

  String? _topupStatus;
  bool _asking = false;

  Future<void> _sendRequest() async {
    if (_asking) return;
    setState(() => _asking = true);
    try {
      final digits = order.amount.replaceAll(RegExp(r'[^0-9]'), '');
      final status = await DanaTopupRemote(GetIt.I<DioFactory>()).request(
        amount: int.tryParse(digits) ?? 0,
        link: order.page.toString(),
      );
      if (!mounted) return;
      setState(() => _topupStatus = status);
    } catch (_) {
      if (!mounted) return;
      setState(() => _topupStatus = null);
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  Future<void> _checkStatus() async {
    try {
      final status = await DanaTopupRemote(GetIt.I<DioFactory>()).status();
      if (!mounted) return;
      setState(() => _topupStatus = status ?? _topupStatus);
    } catch (_) {
      // diam: status lama dibiarkan
    }
  }

  String get _statusText {
    switch (_topupStatus) {
      case 'approved':
        return 'Disetujui, koin sudah masuk.';
      case 'rejected':
        return 'Permintaan ditolak.';
      case 'pending':
        return 'Menunggu persetujuan developer.';
      default:
        return '';
    }
  }


  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await http
          .get(order.qrUri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      final body = jsonDecode(response.body);
      final payload = body is Map && body['payload'] is String ? body['payload'] as String : '';
      if (!mounted) {
        return;
      }
      setState(() {
        if (payload.isEmpty) {
          _failed = true;
        } else {
          _payload = payload;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Bayar dengan DANA',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                order.rupiah,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                '${order.name} · ${order.number}',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              _QrBox(payload: _payload, failed: _failed),
              const SizedBox(height: 8),
              Text(
                'Screenshot layar ini, lalu di aplikasi DANA pilih QRIS → Unggah dari galeri. '
                'Nominal sudah ada di dalam QR, jadi jangan diubah.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _copy(
                        context,
                        order.amount,
                        'Nominal tersalin. Tempel di kolom jumlah, jangan diubah.',
                      ),
                      child: const Text('Salin nominal'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _copy(
                        context,
                        order.number,
                        'Nomor DANA tersalin. Di DANA pilih Kirim, lalu tempel di kolom nomor.',
                      ),
                      child: const Text('Salin nomor'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  _sendRequest();
                  openDanaApp(context);
                },
                child: const Text('Buka aplikasi DANA'),
              ),
              if (_statusText.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _statusText,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _checkStatus,
                child: const Text('Cek status topup'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => openDanaPage(context, order.page),
                child: const Text('Lihat QR dan cara bayar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White card around the code: a dark theme would otherwise paint over the QR's quiet zone and
/// some readers refuse a code without it.
class _QrBox extends StatelessWidget {
  const _QrBox({required this.payload, required this.failed});

  final String? payload;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (payload != null) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: QrImageView(
            data: payload!,
            version: QrVersions.auto,
            size: 220,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
          ),
        ),
      );
    }
    if (failed) {
      return Text(
        'QR belum bisa dimuat. Tekan Lihat QR dan cara bayar untuk membukanya di halaman pembayaran.',
        style: theme.textTheme.bodySmall,
        textAlign: TextAlign.center,
      );
    }
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}

/// Asks the app's own Android channel to open a package. Chrome refuses this handover and shows
/// the Play Store page instead, which is why the tap never reached DANA from the web page.
const MethodChannel _apps = MethodChannel('yahllaa/apps');

Future<bool> _launchPackage(String packageName) async {
  try {
    final opened = await _apps.invokeMethod<bool>('open', {'package': packageName});
    return opened ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> openDanaApp(BuildContext context) async {
  // DANA Kasir is a separate app for business accounts; either one pays the same QRIS.
  var opened = await _launchPackage('id.dana');
  if (!opened) {
    opened = await _launchPackage('id.dana.kasir');
  }
  if (!opened) {
    // No store page: the owner asked for DANA itself, so a phone without it gets a message, not
    // a download link that hides the real problem.
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Aplikasi DANA tidak terbuka. Pastikan DANA terpasang di HP ini.')),
      );
    }
    return;
  }
  if (context.mounted) {
    Navigator.of(context).maybePop();
  }
}

/// Puts a value on the clipboard so the buyer only pastes inside DANA: the transfer screen has no
/// public link that fills its fields, so copying is the closest one can get.
Future<void> _copy(BuildContext context, String value, String message) async {
  try {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
    }
  } catch (_) {}
}

Future<void> openDanaPage(BuildContext context, Uri page) async {
  if (context.mounted) {
    Navigator.of(context).maybePop();
  }
  try {
    await launchUrl(page, mode: LaunchMode.externalApplication);
  } catch (_) {}
}
