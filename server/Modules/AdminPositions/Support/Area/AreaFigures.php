<?php

namespace Modules\AdminPositions\Support\Area;

use Closure;

/**
 * Pengganti minimal AreaFigures milik add-on AdminPositions. Modul AgencyApp
 * mendaftarkan sumber angkanya di sini; tanpa halaman region/country tidak ada
 * yang membacanya.
 */
final class AreaFigures
{
    /** @var array<string, Closure> */
    private static array $sources = [];

    public static function register(string $key, Closure $source): void
    {
        self::$sources[$key] = $source;
    }

    public static function has(string $key): bool
    {
        return isset(self::$sources[$key]);
    }
}
