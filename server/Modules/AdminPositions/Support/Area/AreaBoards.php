<?php

namespace Modules\AdminPositions\Support\Area;

use Closure;

/**
 * Pengganti minimal AreaBoards milik add-on AdminPositions: tempat modul
 * AgencyApp mendaftarkan papan peringkat per negara.
 */
final class AreaBoards
{
    /** @var array<string, Closure> */
    private static array $boards = [];

    public static function register(string $key, Closure $board): void
    {
        self::$boards[$key] = $board;
    }

    public static function has(string $key): bool
    {
        return isset(self::$boards[$key]);
    }
}
