import 'package:flutter/material.dart';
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
            const SizedBox(height: 16),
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

/// Names the package in the intent. From inside the app this always reaches DANA when it is
/// installed; only a browser cannot be trusted to make that handover.
Future<void> openDanaApp(BuildContext context) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse('intent://#Intent;package=id.dana;end'),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    try {
      await launchUrl(
        Uri.parse('https://play.google.com/store/apps/details?id=id.dana'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }
  if (context.mounted) {
    Navigator.of(context).maybePop();
  }
}

Future<void> openDanaPage(BuildContext context, Uri page) async {
  if (context.mounted) {
    Navigator.of(context).maybePop();
  }
  try {
    await launchUrl(page, mode: LaunchMode.externalApplication);
  } catch (_) {}
}
