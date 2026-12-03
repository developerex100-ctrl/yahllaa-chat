<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * #4 (owner decision, 2026-09-29): `percentage_games` is one of the 28
 * tables the 09-29 schema diff found in migrations but missing from the
 * demo. Unlike the other 27, this one is live: App\Models\User::
 * gamePercentage()->percentageGame()->percentage_game is read by
 * LeaderCCgameController::userInformation() (routes/leader-cc-game.php,
 * POST get-user-info), a third-party game-integration endpoint. Without
 * the table the query throws and the endpoint answers 500 on every call.
 *
 * The table already went through create -> drop -> re-create once
 * (2026_02_03_094831, 2026_02_08_083533, 2026_04_29_054831) before ending
 * up missing from the demo with no DROP migration anywhere in this repo's
 * history — its absence is provisioning drift, not a deliberate removal
 * (purge_dead_schema_batch_b.php, 2026-08-31, explicitly names
 * percentage_games as LIVE and leaves it alone).
 *
 * Structure verified against a live table, not just the original
 * migration (feedback-original-migration-is-not-the-schema — the 09-16
 * incident this same rule exists because of): read directly off
 * `SHOW CREATE TABLE` / information_schema.COLUMNS+STATISTICS on a
 * database built by a full, current migrate:fresh (every column type,
 * nullability, default and index confirmed to be exactly what the LAST
 * of the three migrations above produces — decimal(5,2) NOT NULL DEFAULT
 * 2.00 for percentage_game, not the FIRST migration's now-superseded
 * integer column). Only App\Models\PercentageGame::id and
 * ::percentage_game are ever read (grep-verified, #4) — title and the
 * timestamps have no reader, but are kept because they cost nothing and a
 * client's own historical rows (if the table is later found to still
 * exist with data on some install) must not be shaped differently from
 * what this migration would have produced fresh.
 *
 * No data is inserted. The table comes back empty on the demo, exactly
 * as #4 asked — LeaderCCgameController's own `?? 2.00` fallback already
 * covers a user with no percentage_game_users row.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('percentage_games')) {
            return;
        }

        Schema::create('percentage_games', function (Blueprint $table) {
            $table->id();
            $table->string('title')->nullable();
            $table->decimal('percentage_game', 5, 2)->default(2.00);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        // Intentionally a no-op: this migration only fills in a table that
        // should already exist on every client. A client where it is
        // missing gets it back; a client where it was never missing never
        // runs up() in the first place (guarded above). Dropping it on
        // rollback would recreate the exact gap #4 is about.
    }
};
