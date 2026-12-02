<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Owner rule 2026-11-29: "Palestine" only, never "Palestinian Territories". The seeded flag row (id 482) is called "Flag Palestine" now; a
 * server that already holds the old seed gets the same. A column is changed only when its WHOLE value is the old name (an admin's own name is
 * never touched); the picture path stays as it is, because the file lives on each server under that path. Nothing is deleted. The old values
 * are in Database/rollback/2026_11_30_100000_flag_palestine_name.old.json. Safe to run any number of times.
 */
return new class extends Migration
{
    private const OLD = 'Flag Palestinian Territories';

    private const NEW = 'Flag Palestine';

    public function up(): void
    {
        $this->swap(self::OLD, self::NEW);
    }

    /** Only the seeded flag (id 482) goes back; an admin row that happens to be called Flag Palestine is not touched. */
    public function down(): void
    {
        $this->swap(self::NEW, self::OLD, 482);
    }

    private function swap(string $from, string $to, ?int $id = null): void
    {
        if (! Schema::hasTable('emojis')) {
            return;
        }
        foreach (['name', 'name_en'] as $column) {
            if (Schema::hasColumn('emojis', $column)) {
                DB::table('emojis')->where($column, $from)->when($id !== null, fn ($q) => $q->where('id', $id))->update([$column => $to]);
            }
        }
    }
};
