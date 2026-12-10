import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:general/src/core/index.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/profile/seller/seller_status.dart';

/// The seller's own page: the coins the panel put in their stock, and the form
/// that moves them into a user's wallet by ID. Reached from the profile menu,
/// which shows the row only for a seller.
class SellerPage extends StatefulWidget {
  const SellerPage({super.key});

  static const String route = '/seller';

  @override
  State<SellerPage> createState() => _SellerPageState();
}

class _SellerPageState extends State<SellerPage> {
  final TextEditingController _userId = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    SellerStatus.instance.refresh();
    SellerStatus.instance.addListener(_onStatus);
  }

  @override
  void dispose() {
    SellerStatus.instance.removeListener(_onStatus);
    _userId.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _onStatus() {
    if (mounted) setState(() {});
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final int to = int.tryParse(_userId.text.trim()) ?? 0;
    final int coins = int.tryParse(_amount.text.trim()) ?? 0;
    if (to <= 0 || coins <= 0) {
      _say('Isi ID user dan jumlah koin');
      return;
    }
    setState(() => _busy = true);
    try {
      final response = await di<DioFactory>().post(
        '${EndPoints.baseURL}/seller/send',
        data: {'user_id': to, 'amount': coins},
      );
      final data = response.data;
      final ok = data is Map && (data['code'] == 1);
      final msg = data is Map ? '${data['msg'] ?? ''}' : '';
      _say(msg.isEmpty ? (ok ? 'Terkirim $coins koin' : 'Gagal mengirim') : msg);
      if (ok) {
        _amount.clear();
        await SellerStatus.instance.refresh();
      }
    } catch (_) {
      _say('Gagal mengirim, coba lagi');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = SellerStatus.instance;
    final Color primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('Seller'), centerTitle: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Stok koin', style: TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('${status.stock}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Batas harian', style: TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('${status.limit}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _userId,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'ID user penerima',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Jumlah koin',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _busy ? null : _send,
                child: _busy
                    ? const SizedBox(
                        height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Kirim koin'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Koin diambil dari stok seller. Kalau stok kurang, minta tambah ke admin.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
