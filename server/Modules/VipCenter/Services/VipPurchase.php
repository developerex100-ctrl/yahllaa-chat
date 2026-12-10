<?php

declare(strict_types=1);

namespace Modules\VipCenter\Services;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Modules\Mall\Support\StorePayment;
use Modules\VipCenter\Entities\VipLevel;
use Modules\VipCenter\Support\Vips;

/**
 * Buying a VIP with coins, for oneself or as a gift. The charge goes through the store's own payment door (one
 * conditional statement plus its ledger line, replay-safe by key), and the VIPs land in the bag in the same
 * transaction: a refusal takes no coins, and a double tap with the same key takes them once.
 */
class VipPurchase
{
    /** @return array{ok:bool,message:string,count?:int} */
    public function buy(User $user, int $levelId, int $quantity = 1, ?User $giftTo = null): array
    {
        $level = VipLevel::query()->where('enabled', true)->find($levelId);
        if ($level === null || (int) $level->price <= 0) {
            return ['ok' => false, 'message' => 'this VIP level is not for sale'];
        }
        if (! class_exists(StorePayment::class) || ! StorePayment::open()) {
            return ['ok' => false, 'message' => 'the store payment is closed'];
        }

        $count = max(1, min(12, $quantity));
        $target = $giftTo ?? $user;
        if ((int) $target->id === (int) $user->id && $giftTo !== null) {
            return ['ok' => false, 'message' => 'you cannot send a VIP to yourself'];
        }
        $total = (int) $level->price * $count;

        return DB::transaction(function () use ($user, $level, $count, $total, $giftTo, $target): array {
            $key = 'vip-' . $level->id . '-' . $user->id . '-' . $count . '-' . now()->format('YmdHis');
            $charge = StorePayment::charge($user, $total, 'VIP ' . $level->name, $key);
            if ($charge === null) {
                return ['ok' => false, 'message' => 'not enough coins'];
            }

            for ($i = 0; $i < $count; $i++) {
                Vips::award(
                    (int) $target->id,
                    (int) $level->id,
                    null,
                    $giftTo !== null ? 'gift' : 'store',
                    $giftTo !== null ? (int) $user->id : null
                );
            }

            return ['ok' => true, 'message' => $giftTo !== null ? 'VIP sent' : 'bought', 'count' => $count];
        });
    }
}
