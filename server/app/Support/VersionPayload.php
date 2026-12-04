<?php

declare(strict_types=1);

namespace App\Support;

use Closure;

/**
 * version_payload: how a FEATURE adds its part to the cold-start check (POST api/config/app-check) without VersionController
 * naming the feature.
 *
 *   VersionPayload::register('combo', 'owner', fn (): array => ComboSettings::payload());
 *
 * and the controller, which owns the shape of its response:
 *
 *   'some_key' => VersionPayload::value('some_key', (object) []),
 *
 * Rules (the same as UserPayload):
 *  - the DEFAULT is the controller's, written at the call site; it is returned only when NO feature registered the key (the feature
 *    is not installed), never as a fallback for a failure;
 *  - a key is registered once: another owner taking a registered key is a LogicException at boot; the same owner again (a provider
 *    booting twice in one process) replaces quietly; the one exception is a key a feature TOOK OVER (takeOver()): a later register of that
 *    key by any other owner is ignored with one warning, in whatever order the providers boot;
 *  - the closure's exception reaches the caller; its return value is used as is, `null` and `[]` included;
 *  - the closure keeps no state: the worker lives for thousands of requests, and app-check is the hottest endpoint there is, so a
 *    closure reads what it needs once per call and nothing more.
 */
final class VersionPayload
{
    /** @var array<string,array{owner:string,fn:Closure}> */
    private static array $parts = [];

    /**
     * The ONLY moves of a key that takeOver() accepts: key => [the owner that held it => the owner that takes it]. A new line is a decision of the base
     * (a feature, even a third party's, cannot take a key of another from its owner by asking), written here with the reason.
     *
     *  - default_room_background: the room backgrounds add-on answered it before 1.3.21; the voice rooms own it from 1.5.205.
     *
     * @var array<string,array<string,string>>
     */
    private const TAKE_OVERS = [
        'default_room_background' => ['room_backgrounds' => 'voice_rooms'],
    ];

    /** @var array<string,string> key => the owner that took it over: no other owner's register() reaches it */
    private static array $taken = [];

    /** @var array<string,true> the "owner:key" pairs already warned about */
    private static array $warned = [];

    /** @param Closure(): mixed $fn */
    public static function register(string $key, string $owner, Closure $fn): void
    {
        if (! preg_match('/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)?$/D', $key)) {
            throw new \InvalidArgumentException("not a version payload key: {$key}");
        }
        if (isset(self::$taken[$key]) && self::$taken[$key] !== $owner) {
            // an older feature registering what a newer one took over (the boot order decides who comes first): its closure never runs
            if (! isset(self::$warned[$owner . ':' . $key])) {
                self::$warned[$owner . ':' . $key] = true;
                \Illuminate\Support\Facades\Log::warning("version payload '{$key}': the registration by '{$owner}' is ignored, '" . self::$taken[$key] . "' took the key over");
            }

            return;
        }
        if (isset(self::$parts[$key]) && self::$parts[$key]['owner'] !== $owner) {
            throw new \LogicException("version payload '{$key}' is already registered by '" . self::$parts[$key]['owner'] . "' (second registration by '{$owner}')");
        }
        self::$parts[$key] = ['owner' => $owner, 'fn' => $fn];
    }

    /**
     * The key moves to $owner whoever held it, and stays there whichever of the two providers boots first: a feature that took over what an older
     * version of another feature registers (the voice rooms and the default room background, which the room backgrounds add-on answered before 1.3.21).
     * Only a move listed in TAKE_OVERS is accepted, any other is a LogicException. The older closure never runs: a register() of the key by another owner, before or after this call, is ignored with one warning in the log (it is
     * not a LogicException), so the older owner's switch no longer decides whether the key is answered. A key nobody took over keeps the rule above.
     *
     * @param Closure(): mixed $fn
     */
    public static function takeOver(string $key, string $owner, Closure $fn): void
    {
        if (! in_array($owner, self::TAKE_OVERS[$key] ?? [], true)) {
            throw new \LogicException("version payload '{$key}': '{$owner}' may not take it over (the moves the base allows are listed in VersionPayload::TAKE_OVERS)");
        }
        unset(self::$parts[$key]);
        self::$taken[$key] = $owner;
        self::register($key, $owner, $fn);
    }

    public static function value(string $key, mixed $default = null): mixed
    {
        $part = self::has($key) ? self::$parts[$key] : null;

        return $part === null ? $default : ($part['fn'])();
    }

    /**
     * The context the controller passes along ('request', 'signed_in') reaches every closure; a closure that needs none declares none.
     *
     * @param array<string,mixed> $ctx
     * @return array<string, mixed> every registered top-level key with its value, in registration order
     */
    public static function all(array $ctx = []): array
    {
        $out = [];
        foreach (self::$parts as $key => $part) {
            if (! str_contains($key, '.') && \App\Support\FeatureSwitch::ownerOn($part['owner'])) {
                $out[$key] = ($part['fn'])($ctx);
            }
        }

        return $out;
    }

    /**
     * The keys a feature adds INSIDE a block the base owns ('cache_update.some_key'): parent => [key => value].
     *
     * @return array<string, array<string, mixed>>
     */
    public static function nested(array $ctx = []): array
    {
        $out = [];
        foreach (self::$parts as $key => $part) {
            if (str_contains($key, '.') && \App\Support\FeatureSwitch::ownerOn($part['owner'])) {
                [$parent, $child] = explode('.', $key, 2);
                $out[$parent][$child] = ($part['fn'])($ctx);
            }
        }

        return $out;
    }

    public static function has(string $key): bool
    {
        return isset(self::$parts[$key]) && \App\Support\FeatureSwitch::ownerOn(self::$parts[$key]['owner']);
    }

    /** who registered what: for the boot report and the tests */
    public static function registered(): array
    {
        return array_map(fn ($p) => $p['owner'], self::$parts);
    }

    /** tests only */
    public static function flush(): void
    {
        self::$parts = [];
        self::$taken = [];
        self::$warned = [];
    }
}
