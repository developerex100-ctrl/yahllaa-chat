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
    private const DEFAULT_PRIZES = [
        [50, 50],
        [300, 5],
        [1000, 2],
        [2500, 1],
    ];

    /**
     * On as soon as the owner names a lucky gift: one setting to write, not two. `lucky_gift_active`
     * set to 0 is the off switch for somebody who wants to keep the list.
     */
    public static function enabled(): bool
    {
        return self::giftIds() !== [] && self::value('lucky_gift_active') !== '0';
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

    /**
     * Settles one send: feeds the shared pool, rolls, pays the win out of that pool and writes the
     * round. Runs on GiftSent, after the money has committed, and never throws into the gift path.
     */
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

            DB::transaction(function () use ($event, $bet) {
                if (DB::table(self::TABLE)->where('batch_key', $event->batchKey)->exists()) {
                    return;
                }

                // The pool row is the one shared thing every send touches, so it is locked first and
                // held for the whole round: two combo taps cannot both spend the same balance.
                $pool = DB::table('lucky_gift_pool')->where('id', 1)->lockForUpdate()->first();
                $appBps = $pool !== null ? (int) $pool->app_share_bps : 100;
                $hostBps = $pool !== null ? (int) $pool->host_share_bps : 1000;

                $appCut = intdiv($bet * $appBps, 10000);
                $hostCut = intdiv($bet * $hostBps, 10000);
                $contribution = max(0, $bet - $appCut - $hostCut);
                $balance = ($pool !== null ? (int) $pool->balance : 0) + $contribution;

                $cap = $pool !== null ? (int) $pool->daily_win_cap : 0;
                $win = self::roll($bet, (int) $event->senderId, $cap);

                // A win is only paid if the pool can carry it: a jackpot nobody funded is not money.
                if ($win > $balance) {
                    $win = 0;
                }

                $balance -= $win;

                $written = DB::table(self::TABLE)->insertOrIgnore([
                    'user_id' => (int) $event->senderId,
                    'gift_id' => (int) $event->giftId,
                    'place_kind' => mb_substr((string) $event->kind, 0, 40),
                    'place_id' => (int) $event->placeId,
                    'batch_key' => (string) $event->batchKey,
                    'bet_total' => $bet,
                    'win_total' => $win,
                    'app_cut' => $appCut,
                    'host_cut' => $hostCut,
                    'multiplier_bps' => $bet > 0 ? (int) round($win * 10000 / $bet) : 0,
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);

                if ($pool !== null) {
                    DB::table('lucky_gift_pool')->where('id', 1)->update([
                        'balance' => $balance,
                        'updated_at' => now(),
                    ]);
                }

                if ($written < 1 || $win < 1) {
                    return;
                }

                $user = User::query()->find((int) $event->senderId);
                if ($user === null) {
                    return;
                }

                // The platform's own payout path: the same one the daily prize and its tasks use.
                app(GrantsPrize::class)->grant('coins', $user, (string) $win, 0);
            });
        } catch (\Throwable $error) {
            Log::error('lucky gift: settle failed', [
                'batch_key' => $event->batchKey,
                'error' => $error->getMessage(),
            ]);
        }
    }

    /**
     * The odds the panel writes: "multiplier:weight" pairs, weight out of 10.000. Whatever is left
     * over is the zonk, so the panel can never publish a table that pays more often than it says.
     *
     * @return list<array{0: int, 1: int}> [weight, multiplier] in the order the panel wrote them
     */
    public static function prizes(): array
    {
        $raw = self::value('lucky_odds');

        if ($raw === '') {
            return self::DEFAULT_PRIZES;
        }

        $out = [];

        foreach (explode(',', $raw) as $pair) {
            $bits = explode(':', trim($pair));

            if (count($bits) !== 2) {
                continue;
            }

            $multiple = (int) trim($bits[0]);
            $weight = (int) trim($bits[1]);

            if ($multiple < 1 || $weight < 1) {
                continue;
            }

            $out[] = [$weight, $multiple];
        }

        return $out === [] ? self::DEFAULT_PRIZES : $out;
    }

    /** The same table as one line of text, for the panel's field. */
    public static function oddsText(): string
    {
        return implode(',', array_map(
            static fn (array $row) => $row[1] . ':' . $row[0],
            self::prizes(),
        ));
    }

    /** What this send pays, in coins. A daily cap of 0 means no cap. */
    public static function roll(int $bet, int $userId, int $cap = 0): int
    {
        if ($cap <= 0) {
            $cap = (int) self::value('lucky_daily_cap');
        }
        if ($cap > 0 && self::wonToday($userId) >= $cap) {
            return 0;
        }

        $ticket = random_int(1, 10000);
        $edge = 0;
        foreach (self::prizes() as [$chance, $multiple]) {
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

    /** What the shared pool holds now, for the panel and the app's lucky badge. */
    public static function poolBalance(): int
    {
        try {
            return (int) DB::table('lucky_gift_pool')->where('id', 1)->value('balance');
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
            // The number clips are the multiplier, not a coin amount: a 10000 clip means 10000x, and
            // the win is bet x 10000. The card plays one clip per number here, so hand it the
            // multiplier when the app has a clip for it, and nothing when it does not.
            'parts' => self::clipFor((int) $row->multiplier_bps),
            'jp' => (int) $row->win_total >= 1000 ? 1 : 0,
            // The card's look, so the banner can be resized from the panel without a new APK.
            'card' => self::cardStyle(),
            'at' => \Illuminate\Support\Carbon::parse((string) $row->created_at, 'UTC')->toIso8601String(),
            // Who won, for the photo that floats on the left of the banner.
            'name' => self::winnerName($userId),
            'avatar' => self::winnerAvatar($userId),
        ];
    }

    /** The winner's display name; empty when it cannot be read, never a failed round. */
    private static function winnerName(int $userId): string
    {
        try {
            return (string) (\App\Models\User::query()->whereKey($userId)->value('name') ?? '');
        } catch (\Throwable) {
            return '';
        }
    }

    /** The winner's photo link; empty when the user has none or it cannot be read. */
    private static function winnerAvatar(int $userId): string
    {
        try {
            $user = \App\Models\User::query()->find($userId);

            return $user === null ? '' : (string) ($user->avatar ?? '');
        } catch (\Throwable) {
            return '';
        }
    }

    /**
     * The card's look, written as one JSON setting named lucky_card: the banner's width share of the
     * screen, its ratio, the photo size and the ball size, all in dp. Missing keys fall back to the
     * sizes the app shipped with.
     *
     * @return array<string, mixed>
     */
    public static function cardStyle(): array
    {
        $raw = self::value('lucky_card');
        $style = $raw === '' ? [] : (json_decode($raw, true) ?: []);

        return [
            'width_pct' => (float) ($style['width_pct'] ?? 0.62),
            'ratio' => (float) ($style['ratio'] ?? 3),
            'photo_px' => (int) ($style['photo_px'] ?? 76),
            'ball_px' => (int) ($style['ball_px'] ?? 92),
            'burst' => (bool) ($style['burst'] ?? true),
        ];
    }

    /** The multipliers the app carries a number clip for: 10x up to 10000x. */
    private const CLIPS = [
        10, 20, 30, 50, 66, 88, 100, 200, 300, 400, 500, 666, 888,
        1000, 2000, 3000, 4000, 6000, 8000, 9000, 10000,
    ];

    /**
     * What the card should play for this round: the multiplier itself when a clip exists for it,
     * otherwise an empty list so the card falls back to showing the win.
     *
     * @return list<int>
     */
    public static function clipFor(int $multiplierBps): array
    {
        $value = (int) round($multiplierBps / 10000);

        return in_array($value, self::CLIPS, true) ? [$value] : [];
    }

    /** The amounts the app carries a number clip for; anything outside this has no animation. */
    private const PARTS_LADDER = [10000, 9000, 8000, 6000, 4000, 3000, 2000, 1000, 888, 666, 500, 400, 300, 200, 100, 88, 66, 50, 30, 20, 10];

    /**
     * Split a win into at most five numbers that add up to it exactly.
     *
     * Small wins are cut with the ladder, so every part has its own clip. Big wins are split by
     * rounding instead: no clip goes above 10.000, and five ladder steps would leave the last part
     * carrying almost the whole amount, which the card can only show as text.
     *
     * @return list<int>
     */
    public static function parts(int $total): array
    {
        if ($total < 10) {
            return [];
        }

        if ($total > 50000) {
            $count = $total >= 100000000 ? 3 : 5;
            $out = [];
            $left = $total;

            for ($i = 0; $i < $count - 1; $i++) {
                $share = (int) floor($left / ($count - $i));
                $step = 10 ** max(0, strlen((string) $share) - 2);
                $value = max(10, (int) (round($share / $step) * $step));
                $out[] = $value;
                $left -= $value;
            }

            $out[] = $left;

            return array_values(array_filter($out, static fn (int $v) => $v > 0));
        }

        $out = [];
        $left = $total;
        $guard = 0;

        while ($left >= 10 && count($out) < 5 && $guard++ < 16) {
            $value = 0;

            foreach (self::PARTS_LADDER as $candidate) {
                if ($candidate <= $left) {
                    $value = $candidate;
                    break;
                }
            }

            if ($value < 10) {
                break;
            }

            $out[] = $value;
            $left -= $value;
        }

        if ($left > 0 && $out !== []) {
            $out[count($out) - 1] += $left;
        }

        return $out;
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
