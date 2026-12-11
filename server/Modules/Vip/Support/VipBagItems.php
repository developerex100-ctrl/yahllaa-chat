<?php

namespace Modules\Vip\Support;

use App\Models\User;
use App\Support\FeatureCalls;
use Illuminate\Support\Carbon;

/**
 * The frame, bubble and entrance a VIP level points to in the Store: they are not copied here, they go into the user's bag as
 * items of the subscription (packs carrying its vip_user_id) through the Store's own bag writer, so the Store's equip screen
 * puts them on and takes them off, and they live exactly as long as the VIP. With the Store off nothing here runs.
 */
final class VipBagItems
{
    /** 4 = avatar frame, 5 = chat bubble, 6 = entrance, 12 = wabble, 28 = profile frame (the types a user can put on). */
    public const TYPES = [4, 5, 6, 12, 28];

    public static function available(): bool
    {
        return FeatureCalls::has('vip_bag.give');
    }

    /** Writes the level's Store items into the user's bag for this subscription, alive until the VIP ends. */
    public static function deliver(int $userId, int $vipRowId, int $level, $endsAt = null, bool $on = true): void
    {
        if ($userId <= 0 || $vipRowId <= 0 || ! self::available()) {
            return;
        }
        $user = User::find($userId);
        if (! $user) {
            return;
        }

        // no end means a VIP that never ends: the pack follows it with no expiry of its own
        $timestamp = $endsAt ? Carbon::parse($endsAt)->timestamp : Carbon::now()->addYears(30)->timestamp;

        try {
            // the copies written for an earlier end of this same VIP go first, so the ones written now carry the VIP's current end
            $old = \DB::table('packs')->where('vip_user_id', $vipRowId)->whereIn('type', self::TYPES)->pluck('expire', 'id');
            if ($old->isNotEmpty()) {
                \DB::table('packs')->whereIn('id', $old->keys())->update(['expire' => $timestamp]);
            }
            if ($on) {
                // an earlier subscription's frame/bubble/entrance step aside for this one
                FeatureCalls::call('vip_bag.take_off_others', null, $user, $vipRowId, self::TYPES);
            }
            FeatureCalls::call('vip_bag.give', null, $user, $vipRowId, $level, self::TYPES, 'vip-' . $level, $timestamp, $on);
        } catch (\Throwable $e) {
            report($e);
        }
    }

    /** The VIP is gone: its items go with it. */
    public static function discard(int $vipRowId): void
    {
        if ($vipRowId <= 0 || ! FeatureCalls::has('vip_bag.discard_all')) {
            return;
        }
        try {
            FeatureCalls::call('vip_bag.discard_all', null, $vipRowId);
        } catch (\Throwable $e) {
            report($e);
        }
    }

    /** The VIP's main switch: its items on or off, the bag's own items showing again when it goes off. */
    public static function switchAll(int $userId, int $vipRowId, int $level, $endsAt, bool $on): void
    {
        if (! self::available()) {
            return;
        }
        if ($on) {
            self::deliver($userId, $vipRowId, $level, $endsAt, true);

            return;
        }
        try {
            FeatureCalls::call('vip_bag.take_off_all', null, $vipRowId, $userId);
        } catch (\Throwable $e) {
            report($e);
        }
    }
}
