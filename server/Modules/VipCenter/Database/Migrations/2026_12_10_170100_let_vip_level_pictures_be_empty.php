<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** A level can be saved before its pictures are uploaded: the picture columns accept an empty value. */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('vip_levels')) {
            return;
        }
        foreach (['image', 'image_type', 'background'] as $column) {
            if (Schema::hasColumn('vip_levels', $column)) {
                DB::statement("ALTER TABLE `vip_levels` MODIFY `{$column}` VARCHAR(255) NULL DEFAULT ''");
            }
        }
    }

    public function down(): void
    {
    }
};
