<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * A ware belongs to a VIP level: VIP 1 may hand out one entrance and VIP 7 another. Level 0 keeps the old meaning,
 * "every level without its own pick", so rows saved before this change still apply.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('vip_wares') || Schema::hasColumn('vip_wares', 'level_id')) {
            return;
        }

        Schema::table('vip_wares', function (Blueprint $table): void {
            $table->unsignedInteger('level_id')->default(0)->after('id');
        });

        // the old unique index was on privilege alone, which would allow only one row per kind
        foreach (DB::select("SHOW INDEX FROM vip_wares WHERE Key_name = 'vip_wares_privilege_unique'") as $index) {
            Schema::table('vip_wares', function (Blueprint $table): void {
                $table->dropUnique('vip_wares_privilege_unique');
            });
            break;
        }

        Schema::table('vip_wares', function (Blueprint $table): void {
            $table->unique(['level_id', 'privilege'], 'vip_wares_level_privilege_unique');
        });
    }

    public function down(): void
    {
        if (! Schema::hasTable('vip_wares') || ! Schema::hasColumn('vip_wares', 'level_id')) {
            return;
        }

        Schema::table('vip_wares', function (Blueprint $table): void {
            $table->dropUnique('vip_wares_level_privilege_unique');
            $table->dropColumn('level_id');
            $table->unique('privilege');
        });
    }
};
