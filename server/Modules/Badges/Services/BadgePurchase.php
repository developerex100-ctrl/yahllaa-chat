<?php

declare(strict_types=1);

namespace Modules\Badges\Services;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Modules\Badges\Entities\Badge;
use Modules\Mall\Support\StorePayment;

/**
 * Buying a badge in the store with coins. The charge goes through the store's own payment door (one conditional
 * statement plus its ledger line, replay-safe by key), and the badge is given in the same transaction: a refusal
 * takes no coins, and a double tap with the same key takes them once.
 */
class BadgePurchase
{
    /** @return array{ok:bool,message:string,expires_at?:?string} */
    public function buy(User $user, int $badgeId, ?int $days = null): array
    {
        $badge = Badge::query()->find($badgeId);
        if ($badge === null || ! $badge->for_sale || (int) $badge->price <= 0) {
            return ['ok' => false, 'message' => 'this badge is not for sale'];
        }

        if (! class_exists(StorePayment::class) || ! StorePayment::open()) {
            return ['ok' => false, 'message' => 'the store payment is closed'];
        }

        // days: what the buyer asked for, else the badge's own store days (0 = forever)
        $unit = $days !== null && $days > 0 ? $days : (int) $badge->default_days;
        $total = (int) $badge->price;

        return DB::transaction(function () use ($user, $badge, $unit, $total): array {
            $key = 'badge-' . $badge->id . '-' . $user->id . '-' . now()->format('YmdHis');
            $charge = StorePayment::charge($user, $total, (string) $badge->name, $key);
            if ($charge === null) {
                return ['ok' => false, 'message' => 'not enough coins'];
            }

            app(BadgeAwarder::class)->award((int) $user->id, (int) $badge->id, $unit > 0 ? $unit : null, 'store');

            $row = \Modules\Badges\Entities\BadgeUser::query()
                ->where('user_id', $user->id)->where('badge_id', $badge->id)->first();

            return ['ok' => true, 'message' => 'bought', 'expires_at' => $row?->expires_at?->toIso8601String()];
        });
    }
}
