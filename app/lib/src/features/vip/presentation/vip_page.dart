import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../data/vip_api.dart';
import '../data/vip_models.dart';
import '../vip_strings.dart';
import 'vip_extras.dart';

const _bg = Color(0xFF0B0A08), _card = Color(0xFF1A1712), _gold = Color(0xFFD9B46A), _goldLight = Color(0xFFF7DD9C);

class VipPageScreen extends StatefulWidget {
  const VipPageScreen({super.key});
  @override
  State<VipPageScreen> createState() => _VipPageScreenState();
}

class _VipPageScreenState extends State<VipPageScreen> with TickerProviderStateMixin {
  final _api = VipApi();
  VipPage? _page; TabController? _tabs; String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await _api.page();
      final init = p.levels.indexWhere((l) => l.level == p.activeLevel);
      setState(() { _page = p; _tabs = TabController(length: p.levels.length, vsync: this, initialIndex: init < 0 ? 0 : init); });
    } catch (e) { setState(() => _error = '$e'); }
  }

  Future<void> _buy(VipLevel l) async {
    try { final m = await _api.buy(l.level); _snack(m); _load(); } catch (e) { _snack(_reason(e)); }
  }
  /// The server's own sentence (not enough coins, not for sale...), never the raw network exception.
  String _reason(Object e) {
    if (e is DioException) {
      final body = e.response?.data;
      if (body is Map && '${body['message'] ?? ''}'.trim().isNotEmpty) return '${body['message']}';
    }
    return 'Something went wrong, try again';
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final p = _page;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg, foregroundColor: _goldLight, elevation: 0,
        title: const Text('${VipStrings.title} | ${VipStrings.dailyBonus}', style: TextStyle(color: _goldLight, fontWeight: FontWeight.w700)),
        actions: [
          // the coin: the VIPs held; the gift: send a VIP and its history; the gear: switches and what the panel allows
          if (p != null) IconButton(
            tooltip: 'VIP Bag',
            icon: p.coinImage != null ? Image.network(p.coinImage!, width: 22, errorBuilder: (_, __, ___) => const Icon(Icons.monetization_on, color: _gold)) : const Icon(Icons.monetization_on, color: _gold),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VipBagScreen(api: _api))),
          ),
          IconButton(tooltip: 'VIP Gifts', icon: const Icon(Icons.card_giftcard, color: _gold), onPressed: p == null ? null
              : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VipGiftScreen(api: _api, levels: p.levels))).then((_) => _load())),
          IconButton(tooltip: 'VIP Settings', icon: const Icon(Icons.settings, color: _gold), onPressed: p == null ? null
              : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VipSettingsScreen(api: _api, levels: p.levels, reload: _load)))),
        ],
        bottom: _tabs == null ? null : TabBar(
          controller: _tabs, isScrollable: true, tabAlignment: TabAlignment.start,
          labelColor: _bg, unselectedLabelColor: _gold, dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [_goldLight, _gold])),
          tabs: [for (final l in p!.levels) Tab(text: 'VIP ${l.level}')],
        ),
      ),
      body: _error != null ? Center(child: Text(_error!, style: const TextStyle(color: _gold)))
          : p == null ? const Center(child: CircularProgressIndicator(color: _gold))
          : TabBarView(controller: _tabs, children: [for (final l in p.levels) _LevelView(l, p.coinImage, onBuy: () => _buy(l), api: _api, reload: _load)]),
    );
  }
}

class _LevelView extends StatelessWidget {
  final VipLevel l; final String? coin; final VoidCallback onBuy; final VipApi api; final VoidCallback reload;
  const _LevelView(this.l, this.coin, {required this.onBuy, required this.api, required this.reload});

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Text(t, style: const TextStyle(color: _goldLight, fontSize: 16, fontWeight: FontWeight.w700)));

  Widget _grid(List<VipItem> items, int cols) => GridView.count(
    crossAxisCount: cols, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .85,
    children: [for (final i in items) Container(
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(12), border: Border.all(color: _gold.withOpacity(.35))),
      padding: const EdgeInsets.all(8),
      child: Column(children: [
        Expanded(child: i.media != null ? Image.network(i.media!, fit: BoxFit.contain) : const Icon(Icons.workspace_premium, color: _gold, size: 40)),
        const SizedBox(height: 6),
        Text(i.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _goldLight, fontSize: 12)),
      ]),
    )],
  );

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    Container(
      height: 180,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: _gold.withOpacity(.6)),
        gradient: const LinearGradient(colors: [Color(0xFF2A2318), Color(0xFF0F0D0A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        image: l.card != null ? DecorationImage(image: NetworkImage(l.card!), fit: BoxFit.cover) : null),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        l.badge != null ? Image.network(l.badge!, height: 72) : const Icon(Icons.military_tech, color: _gold, size: 72),
        Text('VIP ${l.level}', style: const TextStyle(color: _goldLight, fontSize: 26, fontWeight: FontWeight.w800)),
        if (l.owned && l.expiresAt != null) Text('${VipStrings.owned} · ${vipDate(DateTime.tryParse(l.expiresAt!)?.toLocal())}', style: const TextStyle(color: _gold, fontSize: 12)),
      ]),
    ),
    const SizedBox(height: 10),
    Text(l.name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
    if (l.identity.isNotEmpty) ...[_title(VipStrings.identity), _grid(l.identity, 3)],
    if (l.assets.isNotEmpty) ...[_title(VipStrings.assets), _grid(l.assets, 3)],
    if (l.privileges.isNotEmpty) ...[
      _title(VipStrings.privileges),
      for (final pr in l.privileges) SwitchListTile(
        title: Text(pr.name, style: const TextStyle(color: _goldLight)),
        value: pr.on, activeColor: _gold,
        onChanged: (l.owned && pr.userSwitch) ? (v) async { await api.toggle(l.level, pr.kind, v); reload(); } : null,
      ),
    ],
    _title(VipStrings.packages),
    if (l.owned && !l.worn) OutlinedButton(onPressed: () async { await api.wear(l.level); reload(); },
        style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold)), child: const Text(VipStrings.wear)),
    const SizedBox(height: 8),
    if (l.canBuy) GestureDetector(
      onTap: onBuy,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: const LinearGradient(colors: [_goldLight, _gold, Color(0xFFB08A3E)])),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${l.days} ${VipStrings.days}  ', style: const TextStyle(color: _bg, fontWeight: FontWeight.w700)),
          coin != null ? Image.network(coin!, width: 18) : const Icon(Icons.monetization_on, color: _bg, size: 18),
          Text(' ${_fmt(l.price)}', style: const TextStyle(color: _bg, fontWeight: FontWeight.w800, fontSize: 16)),
        ]),
      ),
    ),
    const SizedBox(height: 24),
  ]);

  static String _fmt(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}
