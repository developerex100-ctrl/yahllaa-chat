<?php

declare(strict_types=1);

namespace Modules\Games\Support;

use App\Admin\Support\PanelSlots;

/**
 * The conditions that open the games for a user. The games name no other feature: every installed feature that gives a user the games
 * (a VIP level, a charged amount, a sender level, an agency...) registers its own condition in the place `games.unlock_conditions`, and
 * the games loop over what is registered. A feature that is not installed (or whose switch is off) registers nothing and is not on the page.
 *
 *   UnlockConditions::register('vip', 'vip', [
 *       'label' => 'Has a VIP level',                 // translation key (the owner's lang file), shown as the condition's name
 *       'hint'  => 'A user with any VIP level ...',   // translation key, the sentence under it
 *       'check' => fn (int $userId, ?int $threshold): bool => ...,   // true when this user meets the condition now
 *       'threshold' => ['config' => 'games_min_level', 'default' => 10, 'label' => '...', 'hint' => '...', 'min' => 0],   // optional: a number the admin sets
 *       'order' => 100,                               // optional, the order on the page
 *   ]);
 *
 * Each condition has an on/off switch on the page (a configs row `games_unlock_<key>_enabled`, on until it is switched off). The first
 * time a user meets any enabled condition the games open for him for good (f_games__unlocks); losing the condition later does not close them.
 */
final class UnlockConditions
{
    public const PLACE = 'games.unlock_conditions';

    /** @param array<string,mixed> $data */
    public static function register(string $key, string $owner, array $data): void
    {
        PanelSlots::register(self::PLACE, $key, $owner, $data);
    }

    /**
     * @return array<string,array{key:string,label:string,hint:string,check:callable,threshold:?array{config:string,default:int,label:string,hint:string,min:int},order:int}>
     */
    public static function all(): array
    {
        $out = [];
        foreach (PanelSlots::all(self::PLACE) as $key => $d) {
            if (! is_callable($d['check'] ?? null)) {
                continue;
            }
            $t = is_array($d['threshold'] ?? null) && is_string($d['threshold']['config'] ?? null) ? $d['threshold'] : null;
            $out[(string) $key] = [
                'key' => (string) $key,
                'label' => (string) ($d['label'] ?? $key),
                'hint' => (string) ($d['hint'] ?? ''),
                'check' => $d['check'],
                'threshold' => $t === null ? null : [
                    'config' => (string) $t['config'],
                    'default' => (int) ($t['default'] ?? 0),
                    'label' => (string) ($t['label'] ?? $t['config']),
                    'hint' => (string) ($t['hint'] ?? ''),
                    'min' => (int) ($t['min'] ?? 0),
                ],
                'order' => (int) ($d['order'] ?? 100),
            ];
        }
        uasort($out, fn (array $a, array $b) => $a['order'] <=> $b['order']);

        return $out;
    }

    public static function enabledKey(string $key): string
    {
        return 'games_unlock_' . $key . '_enabled';
    }

    public static function isEnabled(string $key): bool
    {
        return (string) (\App\Helpers\Common::getConfig(self::enabledKey($key)) ?? '1') !== '0';
    }

    public static function thresholdOf(array $condition): ?int
    {
        $t = $condition['threshold'];
        if ($t === null) {
            return null;
        }
        $raw = \App\Helpers\Common::getConfig($t['config']);

        return $raw === null || trim((string) $raw) === '' ? $t['default'] : max($t['min'], (int) $raw);
    }

    /** the key of the first enabled condition this user meets now, or null */
    public static function firstMet(int $userId): ?string
    {
        foreach (self::all() as $key => $condition) {
            try {
                if (self::isEnabled($key) && (bool) ($condition['check'])($userId, self::thresholdOf($condition))) {
                    return $key;
                }
            } catch (\Throwable $e) {
                // one feature's bug is that feature's condition not opening the games, never a 500 on /my-data
                \Illuminate\Support\Facades\Log::error('games unlock condition failed', ['condition' => $key, 'user_id' => $userId] + \App\Support\FailureForLog::of($e));
            }
        }

        return null;
    }
}
