<?php

declare(strict_types=1);

namespace Modules\GamesUtd\Support;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Modules\GamesUtd\Entities\GameProviderSetting;

/** What the provider's card on the Third Party page shows, and the games line of the appgo:watch-disk report. Plain values, no secret. */
final class ProviderStatus
{
    /** @return array{is_active:bool,app_key_saved:bool}|null the two form facts of the utd provider row; null = no row */
    public static function utdProvider(): ?array
    {
        $row = GameProviderSetting::where('provider_code', 'utd')->first();

        return $row === null ? null : ['is_active' => (int) $row->is_active === 1, 'app_key_saved' => ! empty($row->app_key)];
    }

    /** active providers that hold a key (counted in PHP: the key is stored encrypted, so a SQL emptiness test passes an empty key) */
    public static function activeWithKeyCount(): int
    {
        return GameProviderSetting::where('is_active', true)
            ->get()
            ->filter(fn ($p) => trim((string) $p->app_key) !== '')
            ->count();
    }

    /**
     * A client once had ten games live and ZERO rows in game_provider_settings (2026-09-13). Nothing was broken only because
     * Common::getByCode caches the row with rememberForever; the first cache flush would have answered every provider callback with
     * 4005, indistinguishable from the games being switched off on purpose. So this reads the TABLE, never the cache.
     *
     * @return list<array{problem:bool,line:string}>
     */
    public static function watchRows(): array
    {
        if (! Schema::hasTable('all_games') || ! Schema::hasTable('game_provider_settings')) {
            return [];
        }

        $games = (int) DB::table('all_games')->count();
        if ($games === 0) {
            return [['problem' => false, 'line' => 'مفيش ألعاب مركّبة']];
        }

        $providers = self::activeWithKeyCount();

        return $providers === 0
            ? [['problem' => true, 'line' => sprintf('%d لعبة مركّبة وصفر مزوّد مفعّل — أي مسح للكاش بيوقّف الألعاب', $games)]]
            : [['problem' => false, 'line' => sprintf('%d لعبة و%d مزوّد مفعّل', $games, $providers)]];
    }
}
