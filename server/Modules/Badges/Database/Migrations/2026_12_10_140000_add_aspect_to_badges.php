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
            if (! Schema::hasColumn('badges', 'aspect')) {
                // Width / height of the picture, so the app draws a wide ribbon at the same HEIGHT as a square badge
                // (a ribbon squeezed into a square box would be 8 dp high and unreadable). Filled on save.
                $table->decimal('aspect', 6, 3)->default(1)->after('image_type');
            }
        });
    }

    public function down(): void
    {
        Schema::table('badges', function (Blueprint $table): void {
            if (Schema::hasColumn('badges', 'aspect')) {
                $table->dropColumn('aspect');
            }
        });
    }
};
