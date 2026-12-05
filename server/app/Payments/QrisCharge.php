<?php

declare(strict_types=1);

namespace App\Payments;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The QRIS charge of one coin_logs row: the QR the buyer scans, kept so the payment page can
 * show it again on every refresh. The row is keyed by the coin_logs id, which is also what the
 * Midtrans order id carries (QRIS-<id>), so the notification and the page always meet the same
 * purchase.
 */
final class QrisCharge
{
    public static function ensureTable(): void
    {
        if (Schema::hasTable('qris_charges')) {
            return;
        }

        Schema::create('qris_charges', function ($table) {
            $table->bigIncrements('id');
            $table->unsignedBigInteger('coin_log_id')->unique();
            $table->string('order_id', 64)->index();
            $table->unsignedBigInteger('user_id')->index();
            $table->bigInteger('coins');
            $table->decimal('amount', 14, 2);
            $table->text('qr_string')->nullable();
            $table->text('qr_url')->nullable();
            $table->string('status', 32)->default('pending');
            $table->string('expires_at', 32)->nullable();
            $table->timestamps();
        });
    }

    /** @param array<string,mixed> $values */
    public static function put(int $coinLogId, array $values): void
    {
        self::ensureTable();

        $values['coin_log_id'] = $coinLogId;
        $values['updated_at'] = now();

        $exists = DB::table('qris_charges')->where('coin_log_id', $coinLogId)->exists();

        if ($exists) {
            DB::table('qris_charges')->where('coin_log_id', $coinLogId)->update($values);

            return;
        }

        $values['created_at'] = now();
        DB::table('qris_charges')->insert($values);
    }

    public static function find(int $coinLogId): ?object
    {
        self::ensureTable();

        return DB::table('qris_charges')->where('coin_log_id', $coinLogId)->first();
    }

    public static function markPaid(int $coinLogId): void
    {
        self::ensureTable();

        DB::table('qris_charges')->where('coin_log_id', $coinLogId)->update([
            'status' => 'paid',
            'updated_at' => now(),
        ]);
    }
}
