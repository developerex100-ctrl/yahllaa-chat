<?php

namespace Modules\AdminPositions\Traits;

use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Schema;

/**
 * Pengganti minimal CreatedByTrait milik add-on AdminPositions (regions and
 * countries). Hanya dipakai modul AgencyApp selama AdminPositions asli belum
 * dipasang: mengisi created_by / updated_by bila kolomnya ada.
 */
trait CreatedByTrait
{
    public static function bootCreatedByTrait(): void
    {
        static::creating(function ($model): void {
            $userId = Auth::id();
            if ($userId !== null && self::adminPositionsHasColumn($model, 'created_by')) {
                $model->setAttribute('created_by', $userId);
            }
        });

        static::updating(function ($model): void {
            $userId = Auth::id();
            if ($userId !== null && self::adminPositionsHasColumn($model, 'updated_by')) {
                $model->setAttribute('updated_by', $userId);
            }
        });
    }

    private static function adminPositionsHasColumn($model, string $column): bool
    {
        static $cache = [];

        $table = $model->getTable();

        if (! isset($cache[$table][$column])) {
            $cache[$table][$column] = Schema::hasColumn($table, $column);
        }

        return $cache[$table][$column];
    }
}
