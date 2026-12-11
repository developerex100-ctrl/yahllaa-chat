import 'package:flutter/material.dart';

import 'package:general/src/core/index.dart';
import 'package:general/src/core/constants/end_points.dart';

/// One badge as the app sees it: the catalogue row, and (for a badge this user holds) how it shows.
class BadgeItem {
  BadgeItem({required this.id, required this.name, required this.image, required this.source, required this.held, this.aspect = 1});

  final int id;
  final String name;
  final String image;
  final String source;
  bool held;

  /// width / height of the uploaded picture: a 3:1 badge is drawn 3:1, not squared off.
  final double aspect;

  static BadgeItem fromJson(Map<String, dynamic> json) => BadgeItem(
        id: AppNum.toInt64OrNull(json['id']) ?? 0,
        name: '${json['name'] ?? ''}',
        image: '${json['image'] ?? ''}',
        source: '${json['source'] ?? ''}',
        held: json['held'] == true || json['held'] == 1,
        aspect: (json['aspect'] is num && (json['aspect'] as num) > 0) ? (json['aspect'] as num).toDouble() : 1,
      );

  /// The picture as a URL: the server may store a bare path.
  String get imageUrl {
    if (image.isEmpty) return '';
    if (image.startsWith('http')) return image;
    return '${EndPoints.baseURL}/${image.replaceFirst(RegExp(r'^/+'), '')}';
  }
}

/// The user's badges: which ones show, and in what order. A change is saved at once; a change the
/// server refuses is undone and the user is told.
class BadgesPage extends StatefulWidget {
  const BadgesPage({super.key});

  @override
  State<BadgesPage> createState() => _BadgesPageState();
}

class _BadgesPageState extends State<BadgesPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  final List<BadgeItem> _mine = <BadgeItem>[];
  final List<BadgeItem> _all = <BadgeItem>[];
  final Set<int> _hidden = <int>{};
  bool _busy = false;
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final response = await di<DioFactory>().get('${EndPoints.baseURL}/v2/badges');
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final all = data is Map ? (data['all'] as List<dynamic>? ?? const []) : const [];
      final mine = data is Map ? (data['mine'] as List<dynamic>? ?? const []) : const [];
      _all
        ..clear()
        ..addAll(all.whereType<Map>().map((m) => BadgeItem.fromJson(Map<String, dynamic>.from(m))));
      _mine
        ..clear()
        ..addAll(mine.whereType<Map>().map((m) => BadgeItem.fromJson(Map<String, dynamic>.from(m))));
      _hidden
        ..clear()
        ..addAll(mine.whereType<Map>().where((m) => m['shown'] == false || m['shown'] == 0).map((m) => AppNum.toInt64OrNull(m['id']) ?? 0));
    } catch (_) {
      _error = 'Could not load your badges. Pull to try again.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Sends the whole list: the order the user sees, and the ones switched off.
  Future<void> _save() async {
    final order = _mine.map((b) => b.id).toList();
    final hidden = _hidden.toList();
    setState(() => _busy = true);
    try {
      await di<DioFactory>().post(
        '${EndPoints.baseURL}/v2/badges/wear',
        data: {'order': order, 'hidden': hidden},
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save, put back as it was')));
      }
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Badges'),
        centerTitle: true,
        bottom: AppTabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'My badges'), Tab(text: 'All badges')],
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error.isNotEmpty
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error, textAlign: TextAlign.center)))
                : TabBarView(
                    controller: _tabs,
                    children: [_mineTab(), _allTab()],
                  ),
      ),
    );
  }

  Widget _mineTab() {
    if (_mine.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            Padding(
              padding: EdgeInsets.fromLTRB(24, 60, 24, 24),
              child: Text('You have no badges yet. Win one as a prize, or ask the admin for one.', textAlign: TextAlign.center),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ReorderableListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _mine.length,
        onReorder: (from, to) {
          setState(() {
            final moved = _mine.removeAt(from);
            _mine.insert(to > from ? to - 1 : to, moved);
          });
          _save();
        },
        itemBuilder: (context, index) {
          final badge = _mine[index];
          final shown = !_hidden.contains(badge.id);
          return ListTile(
            key: ValueKey<int>(badge.id),
            leading: _BadgePicture(badge: badge, size: 32),
            title: Text(badge.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(shown ? 'Shown next to your name' : 'Hidden from other people'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: shown,
                  onChanged: (value) {
                    setState(() {
                      if (value) {
                        _hidden.remove(badge.id);
                      } else {
                        _hidden.add(badge.id);
                      }
                    });
                    _save();
                  },
                ),
                ReorderableDragStartListener(index: index, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle))),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _allTab() {
    if (_all.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            Padding(padding: EdgeInsets.fromLTRB(24, 60, 24, 24), child: Text('No badges yet.', textAlign: TextAlign.center)),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _all.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final badge = _all[index];
          final held = _mine.any((m) => m.id == badge.id);
          return ListTile(
            leading: _BadgePicture(badge: badge, size: 32, dim: !held),
            title: Text(badge.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(held ? 'You have this one' : (badge.source.isNotEmpty ? 'Won from ${badge.source}' : 'Locked')),
            trailing: Icon(held ? Icons.check_circle : Icons.lock_outline, color: held ? Colors.green : null),
          );
        },
      ),
    );
  }
}

/// A badge's picture, or its first letter when the picture is missing.
class _BadgePicture extends StatelessWidget {
  const _BadgePicture({required this.badge, required this.size, this.dim = false});

  final BadgeItem badge;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: size / 2,
      child: Text(badge.name.isEmpty ? '?' : badge.name.substring(0, 1).toUpperCase()),
    );
    if (badge.imageUrl.isEmpty) return fallback;
    return Opacity(
      opacity: dim ? 0.4 : 1,
      child: Image.network(
        badge.imageUrl,
        width: size * badge.aspect.clamp(0.4, 6.0),
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
