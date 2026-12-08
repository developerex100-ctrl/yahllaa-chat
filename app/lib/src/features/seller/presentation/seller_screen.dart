import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'package:general/src/features/seller/data/seller_remote.dart';
import 'package:general/src/features/seller/seller_session.dart';

/// Panel seller: stok koin dan pengiriman koin ke user lewat ID.
class SellerScreen extends StatefulWidget {
  const SellerScreen({super.key});

  @override
  State<SellerScreen> createState() => _SellerScreenState();
}

class _SellerScreenState extends State<SellerScreen> {
  final TextEditingController _userId = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final SellerRemote _remote = GetIt.I<SellerRemote>();

  int _stock = 0;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _userId.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final status = await _remote.status();
      if (!mounted) return;
      setState(() {
        _stock = status.stock;
        SellerSession.isSeller = status.isSeller;
      });
    } catch (_) {
      // stok dibiarkan seperti sebelumnya
    }
  }

  int _number(String raw) => int.tryParse(raw.replaceAll('.', '').replaceAll(',', '').trim()) ?? 0;

  Future<void> _send() async {
    final userId = _userId.text.trim();
    final amount = _number(_amount.text);

    if (userId.isEmpty || amount < 1) {
      setState(() => _message = 'Isi ID user dan jumlah koin dulu.');
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      final answer = await _remote.send(userId: userId, amount: amount);
      if (!mounted) return;
      setState(() {
        _message = answer;
        _amount.clear();
      });
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = 'Gagal mengirim: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panel Seller')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: const Text('Stok koin'),
              trailing: Text(
                '$_stock',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _userId,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'ID user penerima',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Jumlah koin',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send),
            label: Text(_busy ? 'Mengirim...' : 'Kirim koin'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(_message!),
          ],
        ],
      ),
    );
  }
}
