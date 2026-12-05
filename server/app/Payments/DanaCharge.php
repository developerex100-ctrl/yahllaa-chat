<?php

declare(strict_types=1);

namespace App\Payments;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * One manual DANA QRIS top up, keyed by the coin_logs id it will pay.
 *
 * Nothing here talks to a gateway: the buyer scans the owner's own QRIS and pays by hand, so the
 * row only carries what the page must show and what the admin needs to decide on. The coins are
 * credited when the admin approves, through the same claim every other gateway uses.
 */
final class DanaCharge
{
    public static function ensureTable(): void
    {
        if (Schema::hasTable('dana_charges')) {
            return;
        }

        Schema::create('dana_charges', function ($table) {
            $table->bigIncrements('id');
            $table->unsignedBigInteger('coin_log_id')->unique();
            $table->unsignedBigInteger('user_id')->index();
            $table->bigInteger('coins');
            $table->decimal('amount', 14, 2);
            $table->string('status', 24)->default('pending');
            $table->string('note', 255)->nullable();
            $table->timestamps();
        });
    }

    /** @param array<string,mixed> $values */
    public static function put(int $coinLogId, array $values): void
    {
        self::ensureTable();

        $values['coin_log_id'] = $coinLogId;
        $values['updated_at'] = now();

        if (DB::table('dana_charges')->where('coin_log_id', $coinLogId)->exists()) {
            DB::table('dana_charges')->where('coin_log_id', $coinLogId)->update($values);

            return;
        }

        $values['created_at'] = now();
        DB::table('dana_charges')->insert($values);
    }

    public static function find(int $coinLogId): ?object
    {
        self::ensureTable();

        return DB::table('dana_charges')->where('coin_log_id', $coinLogId)->first();
    }

    public static function mark(int $coinLogId, string $status, ?string $note = null): void
    {
        self::ensureTable();

        DB::table('dana_charges')->where('coin_log_id', $coinLogId)->update([
            'status' => $status,
            'note' => $note,
            'updated_at' => now(),
        ]);
    }
}
