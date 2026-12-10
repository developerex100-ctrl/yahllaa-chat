<?php

declare(strict_types=1);

namespace Modules\Badges\Services;

use Illuminate\Support\Carbon;
use Modules\Badges\Entities\Badge;
use Modules\Badges\Entities\BadgeUser;

/**
 * Gives a badge to a user, by hand from the panel or as a prize from another feature.
 * A badge already held is extended, never duplicated.
 */
class BadgeAwarder
{
    /** @param int|null $days null = forever */
    public function award(int $userId, int $badgeId, ?int $days = null, string $source = 'admin'): bool
    {
        $badge = Badge::query()->find($badgeId);
        if ($userId <= 0 || $badge === null) {
            return false;
        }

        // 0 or less is the admin's "forever", never a default. No days at all: the badge's own store days apply (0 = forever).
        $forever = $days !== null && $days <= 0;
        if ($days === null && (int) $badge->default_days > 0) {
            $days = (int) $badge->default_days;
        }

        $now = Carbon::now();
        $row = BadgeUser::query()->where('badge_id', $badgeId)->where('user_id', $userId)->first();

        if ($row === null) {
            BadgeUser::query()->create([
                'badge_id' => $badgeId,
                'user_id' => $userId,
                'source' => $source,
                'given_at' => $now,
                'expires_at' => ($forever || $days === null) ? null : $now->copy()->addDays(max(1, $days)),
                'shown' => true,
            ]);

            return true;
        }

        // Extended: a live badge grows from its own end, an expired one from now; forever wins.
        if ($forever || $days === null || $row->expires_at === null) {
            $row->expires_at = null;
        } else {
            $base = $row->expires_at !== null && $row->expires_at->greaterThan($now) ? $row->expires_at : $now->copy();
            $row->expires_at = $base->addDays(max(1, $days));
        }

        $row->source = $source;
        $row->shown = true;
        $row->save();

        return true;
    }

    /** Takes one badge away from a user. */
    public function revoke(int $userId, int $badgeId): bool
    {
        return BadgeUser::query()->where('user_id', $userId)->where('badge_id', $badgeId)->delete() > 0;
    }
}
