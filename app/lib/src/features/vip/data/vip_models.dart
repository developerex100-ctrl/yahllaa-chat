class VipItem {
  final String item, title; final String? media, value;
  VipItem.fromJson(Map j) : item = '${j['item']}', title = '${j['title']}', media = j['media'] ?? j['media_url'], value = j['value']?.toString();
}
class VipPrivilege {
  final int kind; final String name; final String? icon; final bool userSwitch; bool on;
  VipPrivilege.fromJson(Map j) : kind = j['kind'], name = '${j['name']}', icon = j['icon'], userSwitch = j['user_switch'] == true, on = j['on'] == true;
}
class VipLevel {
  final int level, price, days; final String name, color; final String? badge, card, expiresAt;
  final bool canBuy, canGift, owned, worn;
  final List<VipItem> identity, assets; final List<VipPrivilege> privileges;
  VipLevel.fromJson(Map j)
      : level = j['level'], price = j['price'], days = j['days'], name = '${j['name']}', color = j['color'] ?? '#C9A45C',
        badge = j['badge'], card = j['card'], expiresAt = j['expires_at'], canBuy = j['can_buy'] == true,
        canGift = j['can_gift'] == true, owned = j['owned'] == true, worn = j['worn'] == true,
        identity = [for (final e in (j['identity'] ?? [])) VipItem.fromJson(e)],
        assets = [for (final e in (j['assets'] ?? [])) VipItem.fromJson(e)],
        privileges = [for (final e in (j['privileges'] ?? [])) VipPrivilege.fromJson(e)];
}
class VipPage {
  final String? coinImage; final int activeLevel; final List<VipLevel> levels;
  VipPage.fromJson(Map j) : coinImage = j['coin_image'], activeLevel = j['active_level'] ?? 0,
        levels = [for (final e in j['levels']) VipLevel.fromJson(e)];
}

class VipGiftRow {
  final int level, days, price, userId; final String direction, userName; final DateTime? at;
  VipGiftRow.fromJson(Map j)
      : level = (j['level'] ?? 0) as int, days = (j['days'] ?? 0) as int, price = (j['price'] ?? 0) as int,
        userId = (j['user_id'] ?? 0) as int, direction = '${j['direction']}', userName = '${j['user_name'] ?? ''}',
        at = DateTime.tryParse('${j['at'] ?? ''}')?.toLocal();
  bool get sent => direction == 'sent';
}
class VipBagRow {
  final int level; final String name; final bool worn; final DateTime? expiresAt;
  VipBagRow.fromJson(Map j)
      : level = (j['level'] ?? 0) as int, name = '${j['name']}', worn = j['worn'] == true,
        expiresAt = DateTime.tryParse('${j['expires_at'] ?? ''}')?.toLocal();
}
class VipSettings {
  final bool giftEnabled, giftFriendsOnly; final int defaultDays;
  VipSettings.fromJson(Map j)
      : giftEnabled = j['gift_enabled'] == true, giftFriendsOnly = j['gift_friends_only'] == true,
        defaultDays = (j['default_days'] ?? 30) as int;
}
