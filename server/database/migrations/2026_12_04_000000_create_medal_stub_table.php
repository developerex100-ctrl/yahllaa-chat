<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * The table behind the medals stub (App\Support\VoiceRooms\MedalStub).
 *
 * A server without the Medals feature still gets asked for `medals` and
 * `enabledMedals` by the ranking and voice-room modules, sometimes with a
 * constraint on a medal column (`picked`, `is_enable`). Those relations answer
 * `1 = 0`, but MySQL still resolves the columns in the WHERE clause, so the
 * relation needs a real table that carries them. This one is always empty and
 * belongs to the base, so it never collides with the Medals feature's own table.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('medal_stub')) {
            return;
        }

        Schema::create('medal_stub', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id')->nullable()->index();
            $table->unsignedBigInteger('medal_id')->nullable();
            $table->unsignedBigInteger('achievement_level_id')->nullable();
            $table->boolean('picked')->default(false);
            $table->boolean('is_enable')->default(true);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('medal_stub');
    }
};
