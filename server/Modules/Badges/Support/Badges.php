<?php

declare(strict_types=1);

namespace Modules\Badges\Support;

use Illuminate\Support\Carbon;
use Modules\Badges\Entities\Badge;
use Modules\Badges\Entities\BadgeUser;
use Modules\Badges\Services\BadgeAwarder;

/**
 * The badges port: what another feature calls to pay a badge, and what the app reads to draw
 * the badges beside a name. Nothing here throws when the feature is off; the caller gets an empty answer.
 */
final class Badges
{
    /** Gives a badge to a user (null days = forever). True when it was given or extended. */
    public static function award(int $userId, int $badgeId, ?int $days = null, string $source = 'feature'): bool
    {
        return app(BadgeAwarder::class)->award($userId, $badgeId, $days, $source);
    }

    public static function revoke(int $userId, int $badgeId): bool
    {
        return app(BadgeAwarder::class)->revoke($userId, $badgeId);
    }

    /**
     * The badges a set of users holds and shows right now, in the order each user chose.
     *
     * @param  list<int>  $userIds
     * @return array<int, list<array{id:int,name:string,image:string,image_type:string,priority:int}>>
     */
    public static function held(array $userIds): array
    {
        $ids = array_values(array_unique(array_filter(array_map('intval', $userIds))));
        if ($ids === []) {
            return [];
        }

        $now = Carbon::now();
        $rows = BadgeUser::query()
            ->join('badges', 'badges.id', '=', 'badge_users.badge_id')
            ->whereIn('badge_users.user_id', $ids)
            ->where('badge_users.shown', true)
            ->where(function ($q) use ($now): void {
                $q->whereNull('badge_users.expires_at')->orWhere('badge_users.expires_at', '>', $now);
            })
            ->orderByRaw('badge_users.position is null')
            ->orderBy('badge_users.position')
            ->orderByDesc('badges.priority')
            ->orderBy('badges.id')
            ->get([
                'badge_users.user_id',
                'badges.id',
                'badges.name',
                'badges.image',
                'badges.image_type',
                'badges.priority',
                'badges.aspect',
                'badges.prize_source',
            ]);

        $out = [];
        foreach ($rows as $row) {
            $out[(int) $row->user_id][] = [
                'id' => (int) $row->id,
                'name' => (string) $row->name,
                'image' => (string) (getImagePath((string) $row->image) ?? ''),
                'image_type' => (string) $row->image_type,
                'priority' => (int) $row->priority,
                'aspect' => (float) ($row->aspect ?: 1),
                // a badge the VIP feature pays is the VIP badge: the app draws that one beside the name, the rest in the identity row
                'vip' => (string) ($row->prize_source ?? '') === 'VIP',
            ];
        }

        return $out;
    }

    /** @return list<array<string,mixed>> the badges one user holds, held first, with how long is left */
    public static function ofUser(int $userId): array
    {
        $now = Carbon::now();

        return BadgeUser::query()
            ->with('badge')
            ->where('user_id', $userId)
            ->where(function ($q) use ($now): void {
                $q->whereNull('expires_at')->orWhere('expires_at', '>', $now);
            })
            ->orderByRaw('position is null')
            ->orderBy('position')
            ->get()
            ->filter(fn (BadgeUser $row): bool => $row->badge !== null)
            ->map(fn (BadgeUser $row): array => [
                'id' => (int) $row->badge->id,
                'name' => (string) $row->badge->name,
                'image' => (string) (getImagePath((string) $row->badge->image) ?? ''),
                'image_type' => (string) $row->badge->image_type,
                'priority' => (int) $row->badge->priority,
                'aspect' => (float) ($row->badge->aspect ?: 1),
                'shown' => (bool) $row->shown,
                'position' => $row->position,
                'expires_at' => $row->expires_at?->toIso8601String(),
            ])
            ->values()
            ->all();
    }
}
