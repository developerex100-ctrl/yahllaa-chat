<?php

declare(strict_types=1);

namespace App\Lucky;

use App\Models\Config;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Modules\DailyPrize\Contracts\GrantsPrize;
use Modules\Gifts\Events\GiftSent;

/**
 * The lucky gift: a gift the owner marks as lucky pays its sender a multiple of what it cost, by
 * chance. The roll runs on the server, from the GiftSent event, so the client never decides a
 * prize, and the payout goes through the platform's own prize engine (GrantsPrize) instead of
 * writing a balance itself.
 *
 * Everything here lives outside Modules/Gifts: that module is signed, and one byte inside it
 * turns it off. The listener is registered in the app's EventServiceProvider.
 */
final class LuckyGift
{
    public const TABLE = 'lucky_gift_rounds';

    /**
     * Chances in basis points and the multiple of the price each pays. The total is deliberately
     * under 10000 (0.5% x50 + 3% x5 + 10% x2 + 25% x1 = 85%) because a table that pays back more
     * than it takes bleeds the platform on every send.
     */
    private const PRIZES = [
        [50, 50],
        [300, 5],
        [1000, 2],
        [2500, 1],
    ];

    public static function enabled(): bool
    {
        return self::giftIds() !== [] && self::value('lucky_gift_active') === '1';
    }

    /** @return list<int> the gift ids the owner marked as lucky, from `lucky_gift_ids` */
    public static function giftIds(): array
    {
        $raw = self::value('lucky_gift_ids');
        if ($raw === '') {
            return [];
        }

        $ids = [];
        foreach (explode(',', $raw) as $piece) {
            $id = (int) trim($piece);
            if ($id > 0) {
                $ids[] = $id;
            }
        }

        return $ids;
    }

    /** Settles one send: writes the round, then pays the win. Never throws into the gift path. */
    public static function settle(GiftSent $event): void
    {
        try {
            if (! self::enabled() || ! in_array((int) $event->giftId, self::giftIds(), true)) {
                return;
            }

            $bet = (int) round(((float) $event->total) * max(1, count($event->receiverIds)));
            if ($bet < 1) {
                return;
            }

            if (DB::table(self::TABLE)->where('batch_key', $event->batchKey)->exists()) {
                return;
            }

            $win = self::roll($bet, (int) $event->senderId);
            $appCut = intdiv($win * self::bps('lucky_app_share_bps', 100), 10000);
            $hostCut = intdiv($win * self::bps('lucky_host_share_bps', 1000), 10000);
            $paid = max(0, $win - $appCut - $hostCut);

            $written = DB::transaction(function () use ($event, $bet, $paid, $appCut, $hostCut) {
                return DB::table(self::TABLE)->insertOrIgnore([
                    'user_id' => (int) $event->senderId,
                    'gift_id' => (int) $event->giftId,
                    'place_kind' => mb_substr((string) $event->kind, 0, 40),
                    'place_id' => (int) $event->placeId,
                    'batch_key' => (string) $event->batchKey,
                    'bet_total' => $bet,
                    'win_total' => $paid,
                    'app_cut' => $appCut,
                    'host_cut' => $hostCut,
                    'multiplier_bps' => $bet > 0 ? (int) round($paid * 10000 / $bet) : 0,
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            });

            if ($written < 1 || $paid < 1) {
                return;
            }

            $user = User::query()->find((int) $event->senderId);
            if ($user === null) {
                return;
            }

            // The platform's own payout path: the same one the daily prize and its tasks use. Paid in
            // the same transaction as the row, so a failed payout leaves no round that claims a win.
            DB::transaction(function () use ($user, $paid) {
                app(GrantsPrize::class)->grant('coins', $user, (string) $paid, 0);
            });
        } catch (\Throwable $error) {
            Log::error('lucky gift: settle failed', [
                'batch_key' => $event->batchKey,
                'error' => $error->getMessage(),
            ]);
        }
    }

    /** What this send pays, in coins. A daily cap of 0 means no cap. */
    public static function roll(int $bet, int $userId): int
    {
        $cap = (int) self::value('lucky_daily_cap');
        if ($cap > 0 && self::wonToday($userId) >= $cap) {
            return 0;
        }

        $ticket = random_int(1, 10000);
        $edge = 0;
        foreach (self::PRIZES as [$chance, $multiple]) {
            $edge += $chance;
            if ($ticket <= $edge) {
                return $bet * $multiple;
            }
        }

        return 0;
    }

    public static function wonToday(int $userId): int
    {
        try {
            return (int) DB::table(self::TABLE)
                ->where('user_id', $userId)
                ->where('created_at', '>=', now()->startOfDay())
                ->sum('win_total');
        } catch (\Throwable) {
            return 0;
        }
    }

    /** The sender's newest round, for the card the app shows right after a gift. */
    public static function lastRound(int $userId): ?array
    {
        try {
            $row = DB::table(self::TABLE)->where('user_id', $userId)->orderByDesc('id')->first();
        } catch (\Throwable) {
            return null;
        }

        if ($row === null) {
            return null;
        }

        return [
            'id' => (int) $row->id,
            'gift_id' => (int) $row->gift_id,
            'bet' => (int) $row->bet_total,
            'win' => (int) $row->win_total,
            'multiplier' => round(((int) $row->multiplier_bps) / 10000, 2),
            'at' => (string) $row->created_at,
        ];
    }

    private static function bps(string $name, int $fallback): int
    {
        $value = (int) self::value($name);

        return $value > 0 ? $value : $fallback;
    }

    private static function value(string $name): string
    {
        try {
            return trim((string) (Config::query()->where('name', $name)->value('value') ?? ''));
        } catch (\Throwable) {
            return '';
        }
    }
}
