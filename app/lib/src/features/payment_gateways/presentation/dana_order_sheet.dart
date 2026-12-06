import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    builder: (sheet) => _DanaOrderBody(order: order),
  );
}

class _DanaOrderBody extends StatelessWidget {
  const _DanaOrderBody({required this.order});

  final DanaOrder order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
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
            const SizedBox(height: 12),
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
            Row(
              children: [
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
                const SizedBox(width: 8),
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
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => openDanaApp(context),
              child: const Text('Buka aplikasi DANA'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => openDanaPage(context, order.page),
              child: const Text('Lihat QR dan cara bayar'),
            ),
          ],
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
