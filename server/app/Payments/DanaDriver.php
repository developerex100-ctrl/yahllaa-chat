<?php

declare(strict_types=1);

namespace App\Payments;

use App\Helpers\Common;
use App\Models\Config;
use Illuminate\Http\Request;
use Modules\PaymentGateways\Entities\Coin;
use Modules\PaymentGateways\Support\GatewayDriver;
use Modules\Wallet\Entities\CoinLog;

/**
 * Top up paid to the owner's own QRIS (a DANA business QRIS), with no gateway in the middle.
 *
 * The buyer taps a package, the app opens /bayar/<coin_logs id>, the page shows the owner's QRIS
 * for exactly that amount, the buyer pays from any bank or e wallet app, presses "Saya sudah bayar",
 * and the admin approves in /admin/dana-orders. Approval credits through
 * PaymentTrait::webhookPayment, the one claim path every gateway uses, so the coins arrive once
 * and the row says dana.
 *
 * The money lands in the owner's DANA balance directly, which is why this exists: no settlement
 * bank account is involved. The price of that is manual approval, and a QRIS without an amount
 * inside it, so the page must shout the exact rupiah the buyer has to send.
 */
final class DanaDriver extends GatewayDriver
{
    public const TYPE = 'dana';

    public function type(): string
    {
        return self::TYPE;
    }

    public function addon(): string
    {
        return 'payment_gateways';
    }

    /** No QRIS saved, or the owner switched it off: not offered, so nobody taps into a dead end. */
    public function offered(): bool
    {
        return self::payload() !== '' && self::active();
    }

    public function begin(Request $request, Coin $coin, CoinLog $order, $payer): mixed
    {
        $amount = self::idr((float) $coin->usd);

        if ($amount < 1) {
            return Common::apiResponse(false, 'package is not priced', null, 422);
        }

        $coinLogId = (int) $order->getKey();

        DanaCharge::put($coinLogId, [
            'user_id' => (int) $order->user_id,
            'coins' => (int) $coin->coin,
            'amount' => $amount,
            'status' => 'pending',
        ]);

        // The link carries the amount and the number as well: the app shows them in its own sheet and
        // hands the tap to the DANA app directly, because a browser refuses to open DANA and lands on
        // its Play Store page instead. The page itself ignores the extra fields.
        $link = url('/bayar/' . $coinLogId)
            . '?dana_amount=' . $amount
            . '&dana_number=' . rawurlencode((string) self::configValue('dana_number'))
            . '&dana_name=' . rawurlencode((string) self::configValue('dana_name'));

        return Common::apiResponse(true, '', $link);
    }

    /**
     * The rupiah the buyer must send: the package price times the same rate the app shows, then
     * snapped to the nearest 500. The snap matters because the price is stored in dollars, so a rate
     * change leaves a rupiah and a bit over, and a QR that asks for 10.001 while the page says
     * 10.000 is a payment nobody can match against the mutation.
     */
    public static function idr(float $usd): int
    {
        $raw = $usd * self::rate();

        if ($raw < 500) {
            return (int) round($raw);
        }

        return (int) (round($raw / 500) * 500);
    }

    public static function payload(): string
    {
        $payload = self::configValue('qris_payload');

        return str_starts_with($payload, '000201') ? $payload : '';
    }

    public static function active(): bool
    {
        return self::configValue('qris_active') === '1';
    }

    public static function danaNumber(): string
    {
        return self::configValue('dana_number');
    }

    public static function danaName(): string
    {
        return self::configValue('dana_name');
    }

    public static function rate(): float
    {
        $rate = (float) self::configValue('midtrans_idr_rate');

        return $rate > 0 ? $rate : 16000.0;
    }

    private static function configValue(string $name): string
    {
        try {
            $row = Config::query()->where('name', $name)->first();

            return trim((string) ($row->value ?? ''));
        } catch (\Throwable) {
            return '';
        }
    }
}
