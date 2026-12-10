<?php

declare(strict_types=1);

namespace Modules\VipCenter\Support;

use Illuminate\Support\Carbon;
use Modules\VipCenter\Entities\UserVip;
use Modules\VipCenter\Entities\VipLevel;

/**
 * VIP as the app asks for it: the levels on sale, what a user owns, which one runs, and the two ways a VIP arrives
 * (bought or given). A VIP waits in the bag and its days start on first use; only one runs at a time.
 */
class Vips
{
    /** The privilege kinds a level may carry, and the feature each one needs. */
    public const PRIVILEGES = [
        'vip_icon' => ['VIP icon', null],
        'avatar_frame' => ['Avatar frame', 'store'],
        'profile_frame' => ['Profile frame', 'store'],
        'chat_bubble' => ['Chat bubble', 'chat'],
        'entrance' => ['Entrance', 'room'],
        'entrance_banner' => ['Entrance banner', 'room'],
        'gift_banner' => ['Gift banner', 'gift'],
        'colored_name' => ['Colored name', 'profile'],
        'hide_visits' => ['Hide profile visits', 'profile'],
        'hide_country' => ['Hide country', 'profile'],
        'animated_avatar' => ['Animated profile picture', 'profile'],
        'hide_last_seen' => ['Hidden last seen', 'chat'],
        'hide_read' => ['Hidden read receipts', 'chat'],
        'kick_protection' => ['Protected from kicks', 'room'],
        'ban_protection' => ['Protected from bans', 'room'],
        'hidden_room' => ['Hidden room', 'room'],
        'anonymous_entry' => ['Anonymous entry', 'room'],
    ];

    /** @return list<VipLevel> the levels on sale, cheapest number first */
    public static function levels(): array
    {
        return VipLevel::query()->where('enabled', true)->orderBy('number')->get()->all();
    }

    /** @return list<array<string,mixed>> the VIPs this user owns, running or waiting */
    public static function ofUser(int $userId): array
    {
        $now = Carbon::now();

        return UserVip::query()
            ->with('level')
            ->where('user_id', $userId)
            ->orderByDesc('id')
            ->get()
            ->map(fn (UserVip $row): array => self::shape($row, $now))
            ->values()
            ->all();
    }

    /** The VIP that runs now, if any. */
    public static function activeOf(int $userId): ?array
    {
        $now = Carbon::now();
        $row = UserVip::query()->with('level')->where('user_id', $userId)->where('active', true)->orderByDesc('id')->first();
        if ($row === null) {
            return null;
        }
        if ($row->expires_at !== null && $row->expires_at->lessThanOrEqualTo($now)) {
            $row->active = false;
            $row->save();

            return null;
        }

        return self::shape($row, $now);
    }

    /** Who holds a running VIP, for a screen that draws the badge beside a name. @return array<int,array<string,mixed>> */
    public static function held(array $userIds): array
    {
        $ids = array_values(array_filter(array_map('intval', $userIds)));
        if ($ids === []) {
            return [];
        }
        $now = Carbon::now();
        $out = [];
        $rows = UserVip::query()->with('level')->whereIn('user_id', $ids)->where('active', true)->orderByDesc('id')->get();
        foreach ($rows as $row) {
            if (isset($out[(int) $row->user_id])) {
                continue;
            }
            if ($row->expires_at !== null && $row->expires_at->lessThanOrEqualTo($now)) {
                continue;
            }
            $level = $row->level;
            $out[(int) $row->user_id] = [
                'level' => (int) ($level?->number ?? 0),
                'name' => (string) ($level?->name ?? ''),
                'image' => (string) ($level?->image ?? ''),
                'color_gold' => (string) ($level?->color_gold ?? ''),
                'privileges' => $level?->privilegeList() ?? [],
                'expires_at' => $row->expires_at?->toIso8601String(),
            ];
        }

        return $out;
    }

    /** Gives a VIP, unopened. Days null means the level's own duration; 0 means forever. */
    public static function award(int $userId, int $levelId, ?int $days = null, string $source = 'admin', ?int $giftedBy = null): bool
    {
        $level = VipLevel::query()->find($levelId);
        if ($userId <= 0 || $level === null) {
            return false;
        }
        $unit = $days ?? (int) $level->days;

        UserVip::query()->create([
            'user_id' => $userId,
            'level_id' => $levelId,
            'days' => max(0, $unit),
            'used_at' => null,
            'expires_at' => null,
            'active' => false,
            'source' => $source,
            'gifted_by' => $giftedBy,
        ]);

        return true;
    }

    /** Switches one of the user's VIPs on; the one that ran before stops. A VIP whose days ended cannot start. */
    public static function activate(int $userId, int $rowId): array
    {
        $now = Carbon::now();
        $row = UserVip::query()->where('user_id', $userId)->whereKey($rowId)->first();
        if ($row === null) {
            return ['ok' => false, 'message' => 'you do not own this VIP'];
        }
        if ($row->expires_at !== null && $row->expires_at->lessThanOrEqualTo($now)) {
            return ['ok' => false, 'message' => 'this VIP has ended'];
        }

        // The days start on first use, not on the day it was bought.
        if ($row->used_at === null) {
            $row->used_at = $now;
            $row->expires_at = (int) $row->days > 0 ? $now->copy()->addDays((int) $row->days) : null;
        }

        UserVip::query()->where('user_id', $userId)->where('active', true)->whereKeyNot($row->id)->update(['active' => false]);
        $row->active = true;
        $row->save();

        return ['ok' => true, 'message' => 'VIP is on', 'expires_at' => $row->expires_at?->toIso8601String()];
    }

    /** Stops the running VIP; its days keep counting down. */
    public static function stop(int $userId): bool
    {
        return UserVip::query()->where('user_id', $userId)->where('active', true)->update(['active' => false]) > 0;
    }

    /** @return array<string,mixed> */
    private static function shape(UserVip $row, Carbon $now): array
    {
        $level = $row->level;
        $left = null;
        if ($row->expires_at !== null) {
            $left = max(0, (int) ceil($now->diffInSeconds($row->expires_at, false) / 86400));
        }

        return [
            'id' => (int) $row->id,
            'level_id' => (int) $row->level_id,
            'level' => (int) ($level?->number ?? 0),
            'name' => (string) ($level?->name ?? ''),
            'image' => (string) ($level?->image ?? ''),
            'color_gold' => (string) ($level?->color_gold ?? ''),
            'privileges' => $level?->privilegeList() ?? [],
            'days' => (int) $row->days,
            'days_left' => $left,
            'used' => $row->used_at !== null,
            'active' => (bool) $row->active,
            'expired' => $row->expires_at !== null && $row->expires_at->lessThanOrEqualTo($now),
            'source' => (string) $row->source,
            'gifted_by' => $row->gifted_by !== null ? (int) $row->gifted_by : null,
            'expires_at' => $row->expires_at?->toIso8601String(),
        ];
    }
}
