<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('badges', function (Blueprint $table): void {
            if (! Schema::hasColumn('badges', 'default_days')) {
                // The store duration: days a badge lasts when it is bought or sent without its own days (0 = forever).
                $table->unsignedInteger('default_days')->default(0)->after('priority');
            }
            if (! Schema::hasColumn('badges', 'price')) {
                // Coins a user pays in the badge store (0 = not for sale, only given or won).
                $table->unsignedBigInteger('price')->default(0)->after('default_days');
            }
            if (! Schema::hasColumn('badges', 'for_sale')) {
                $table->boolean('for_sale')->default(false)->after('price');
            }
            if (! Schema::hasColumn('badges', 'prize_source')) {
                // Where a user can win it, shown on the locked card of the app ("Weekly Star").
                $table->string('prize_source', 100)->nullable()->after('for_sale');
            }
        });
    }

    public function down(): void
    {
        Schema::table('badges', function (Blueprint $table): void {
            foreach (['prize_source', 'for_sale', 'price', 'default_days'] as $column) {
                if (Schema::hasColumn('badges', $column)) {
                    $table->dropColumn($column);
                }
            }
        });
    }
};
