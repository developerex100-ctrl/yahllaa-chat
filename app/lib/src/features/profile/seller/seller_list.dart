import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:general/src/core/index.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/wallet/wallet_slots.dart';

/// One registered coin seller, as the seller API lists them.
class SellerUser {
  const SellerUser({
    required this.id,
    required this.name,
    required this.avatar,
    required this.phone,
    required this.wa,
  });

  final int id;
  final String name;
  final String avatar;
  final String phone;
  final String wa;
}

/// The "Seller" tab of the wallet: the users the panel registered as coin
/// sellers, each with a message button (the app's chat) and a WhatsApp button.
final PlaceEntry sellerWalletTab = PlaceEntry(
  id: 'seller_list',
  feature: 'seller',
  order: 30,
  data: <String, Object?>{
    'titleKey': 'Seller',
    'builder': (BuildContext context) => const SellerListView(),
    'visible': (BuildContext context) => true,
  },
);

class SellerListView extends StatefulWidget {
  const SellerListView({super.key});

  @override
  State<SellerListView> createState() => _SellerListViewState();
}

class _SellerListViewState extends State<SellerListView> {
  List<SellerUser> _sellers = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final response = await di<DioFactory>().get('${EndPoints.baseURL}/seller/list');
      final data = response.data;
      final out = <SellerUser>[];
      if (data is Map && data['data'] is List) {
        for (final row in data['data'] as List) {
          if (row is! Map) continue;
          out.add(SellerUser(
            id: int.tryParse('${row['id'] ?? 0}') ?? 0,
            name: '${row['name'] ?? ''}',
            avatar: '${row['avatar'] ?? ''}',
            phone: '${row['phone'] ?? ''}',
            wa: '${row['wa'] ?? ''}',
          ));
        }
      }
      if (!mounted) return;
      setState(() {
        _sellers = out;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _chat(SellerUser seller) {
    Places.entry('chats.open', 'chats')
        ?.get<Future<void> Function(BuildContext, Map<String, Object?>)>('openConversation')
        ?.call(context, <String, Object?>{
      'hasColorName': false,
      'name': seller.name,
      'image': seller.avatar,
      'userId': '${seller.id}',
    });
  }

  Future<void> _whatsapp(SellerUser seller) async {
    final String link = seller.wa.trim().isNotEmpty
        ? seller.wa.trim()
        : 'https://wa.me/${seller.phone.replaceAll(RegExp(r'[^0-9]'), '')}';
    final Uri? uri = Uri.tryParse(link);
    final bool opened =
        uri != null && await canLaunchUrl(uri) && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('WhatsApp tidak terbuka di perangkat ini')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Gagal memuat daftar seller'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_sellers.isEmpty) {
      return const Center(child: Text('Belum ada seller terdaftar'));
    }
    final Color primary = Theme.of(context).colorScheme.primary;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _sellers.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final seller = _sellers[i];
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                ClipOval(
                  child: Container(
                    width: 46,
                    height: 46,
                    color: primary.withValues(alpha: 0.15),
                    alignment: Alignment.center,
                    child: seller.avatar.trim().isEmpty
                        ? Icon(Icons.person, color: primary)
                        : ImageWidget(
                            image: seller.avatar,
                            width: 46,
                            height: 46,
                            boxFit: BoxFit.cover,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seller.name.trim().isEmpty ? 'Seller ${seller.id}' : seller.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        seller.phone,
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Pesan',
                  onPressed: () => _chat(seller),
                  icon: const Icon(Icons.chat_bubble_outline),
                ),
                IconButton(
                  tooltip: 'WhatsApp',
                  onPressed: () => _whatsapp(seller),
                  icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
