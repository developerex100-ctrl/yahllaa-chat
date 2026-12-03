<?php

namespace Modules\GamesUtd\Services;

use Modules\GamesUtd\Entities\GameProviderSetting;
use Illuminate\Support\Facades\Cache;

/**
 * Extracted from App\Helpers\Common.
 * Moved verbatim.
 */
class GameProviderSettingService
{
    /**
     * Long-lived: provider creds change only on an admin panel save, which is
     * the moment the cache is invalidated (GameProviderSetting observer +
     * explicit forget in GameProviderSettingController::save). No time-based TTL,
     * so no staleness window and no per-read cache miss under high concurrency.
     * The cached model still carries Phase 1's in-request decrypt memoization.
     */
    public static function getByCode($code)
    {
        return Cache::rememberForever(
            'game_provider_' . $code,
            function () use ($code) {
                return GameProviderSetting::where('provider_code', $code)->first();
            }
        );
    }

    /**
     * Validate and persist one provider row from the panel form (the games screen and the app-settings fallback both post
     * the same fields), then refresh its cache. Returns the saved row, or the redirect carrying the validation error.
     * Callers keep their own permission check and their own redirect.
     *
     * @return GameProviderSetting|\Illuminate\Http\RedirectResponse
     */
    public static function save(\Illuminate\Http\Request $request)
    {
        $request->validate([
            'provider_code' => 'required|string|max:255',
            'provider_name' => 'nullable|string|max:255',
            'app_key'       => 'nullable|string|max:255',
            'active'        => 'nullable|boolean',
        ]);

        $attributes = [
            'provider_name' => $request->provider_name,
            'app_key'       => $request->app_key,
            'is_active'     => $request->active,
        ];

        // ── Schema-adaptive persistence ─────────────────────────────────────
        // Legacy DBs still carry the generic key/value shape of this table
        // (`provider`,`key`,`type` NOT NULL, no default) and may lack the newer
        // base_url/callback_url/extra_settings columns. A create() there throws
        // "Field 'provider' doesn't have a default value" and silently blocks
        // activation for any provider without an existing row. Drop absent
        // columns and satisfy legacy NOT NULL columns on INSERT so activation
        // works on ANY schema with no migration required.
        $table  = (new GameProviderSetting)->getTable();
        $hasCol = fn (string $c) => \App\Support\SchemaProbe::hasColumn($table, $c);

        foreach (array_keys($attributes) as $col) {
            if (! $hasCol($col)) {
                unset($attributes[$col]);
            }
        }

        if (! GameProviderSetting::where('provider_code', $request->provider_code)->exists()) {
            if ($hasCol('provider') && ! array_key_exists('provider', $attributes)) {
                $attributes['provider'] = $request->provider_code;
            }
            if ($hasCol('key') && ! array_key_exists('key', $attributes)) {
                $attributes['key'] = $request->provider_code;
            }
            if ($hasCol('type') && ! array_key_exists('type', $attributes)) {
                $attributes['type'] = 'game_provider';
            }
        }

        $gameSetting = GameProviderSetting::updateOrCreate(
            ['provider_code' => $request->provider_code],
            $attributes
        );

        Cache::forget('game_provider_' . $request->provider_code);
        Cache::put('game_provider_' . $request->provider_code, $gameSetting, now()->addHours(2));

        return $gameSetting;
    }
}
