<?php

namespace Modules\Games\Support;

use Illuminate\Support\Facades\Cache;
use Modules\Games\Entities\AllGame;
use App\Support\I18n\Translated;

/**
 * The games a client has switched on, as pictures for another feature's page (games.enabled_icons; the Game welfare hero, 2026-11-23):
 * [id, name in the reader's language, icon url, order], the first $limit by catalogue order (the id: the panel has no order column).
 * A game is listed when the games page would list it (enabled, with a link) and it has a picture.
 *
 * One read of all_games and one of the names' translations, then cached for TTL seconds per language and size. Saving or deleting a
 * game drops every cached list at once (the version key); a name changed on the translation screen shows within TTL.
 */
final class EnabledIcons
{
    public const DEFAULT_LIMIT = 8;
    public const MAX_LIMIT = 50;
    private const TTL = 600;
    private const VERSION = 'games.enabled_icons.version';

    /** @return list<array{id: int, name: string, icon: string, order: int}> */
    public function list(int $limit = self::DEFAULT_LIMIT): array
    {
        $limit = max(1, min($limit, self::MAX_LIMIT));
        $version = (string) Cache::rememberForever(self::VERSION, fn (): string => (string) hrtime(true));
        $key = 'games.enabled_icons.' . $version . '.' . app()->getLocale() . '.' . $limit;

        return Cache::remember($key, self::TTL, fn (): array => $this->read($limit));
    }

    /** every cached list goes stale at once: the next read builds a new version */
    public static function forget(): void
    {
        Cache::forget(self::VERSION);
    }

    /** @return list<array{id: int, name: string, icon: string, order: int}> */
    private function read(int $limit): array
    {
        $games = AllGame::query()
            ->select(['id', 'name', 'image'])
            ->where('is_enable', true)
            ->where(fn ($q) => $q->whereNotNull('url')->where('url', '!=', ''))
            ->where(fn ($q) => $q->whereNotNull('image')->where('image', '!=', ''))
            ->orderBy('id')
            ->limit($limit)
            ->get();
        $names = Translated::many($games, 'name');

        $out = [];
        foreach ($games as $i => $game) {
            $out[] = [
                'id' => (int) $game->id,
                'name' => $names[$game->id] ?? '',
                'icon' => (string) getImagePath($game->image),
                'order' => $i + 1,
            ];
        }

        return $out;
    }
}
