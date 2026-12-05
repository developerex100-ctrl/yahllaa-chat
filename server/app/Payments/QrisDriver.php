<?php

declare(strict_types=1);

namespace App\Payments;

use App\Helpers\Common;
use App\Models\Config;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Modules\PaymentGateways\Entities\Coin;
use Modules\PaymentGateways\Support\GatewayDriver;
use Modules\Wallet\Entities\CoinLog;

/**
 * QRIS top up through Midtrans Snap.
 *
 * The app buys a coin package the ordinary way (coins/buyCoins): the core writes the pending
 * coin_logs row and asks this driver to start the payment. The driver opens one Snap
 * transaction for that row and answers the redirect link, which is what the app opens in the
 * browser (the QRIS code lives on Midtrans's page). Midtrans then calls /api/qris/notification,
 * and the settlement credits the coins through PaymentTrait::webhookPayment: the same claim,
 * ledger line and charge level every other gateway uses, idempotent on coin_logs.trx.
 *
 * It is part of the payment gateways feature itself, not an add-on: addon() answers
 * payment_gateways, so the gateway follows that feature's switch.
 */
final class QrisDriver extends GatewayDriver
{
    /** payment_coins.type of this gateway */
    public const TYPE = 'qris';

    public function type(): string
    {
        return self::TYPE;
    }

    public function addon(): string
    {
        return 'payment_gateways';
    }

    /** A gateway with no server key cannot be charged: it is not offered at all, so no tap fails on it. */
    public function offered(): bool
    {
        return self::serverKey() !== '' && self::rate() > 0;
    }

    public function begin(Request $request, Coin $coin, CoinLog $order, $payer): mixed
    {
        $amount = (int) round(((float) $coin->usd) * self::rate());

        if ($amount < 1) {
            return Common::apiResponse(false, 'package is not priced', null, 422);
        }

        // the core's own row id travels in the order id: the notification finds the order back with it, whatever else changes
        $orderId = 'QRIS-' . $order->getKey();

        $response = Http::withBasicAuth(self::serverKey(), '')
            ->acceptJson()
            ->timeout(25)
            ->post(self::baseUrl() . '/snap/v1/transactions', [
                'transaction_details' => [
                    'order_id' => $orderId,
                    'gross_amount' => $amount,
                ],
                'enabled_payments' => ['other_qris'],
                'expiry' => ['unit' => 'minutes', 'duration' => 30],
            ]);

        $body = $response->json() ?: [];
        $url = (string) ($body['redirect_url'] ?? '');

        if ($url === '') {
            Log::warning('qris snap refused', ['order' => $orderId, 'body' => $body]);

            return Common::apiResponse(false, 'QRIS is not available right now', null, 502);
        }

        return Common::apiResponse(true, '', $url);
    }

    public static function serverKey(): string
    {
        $key = self::configValue('midtrans_server_key');

        return $key !== '' ? $key : trim((string) env('MIDTRANS_SERVER_KEY', ''));
    }

    public static function production(): bool
    {
        return self::configValue('midtrans_is_production') === '1';
    }

    /** IDR for one USD: the package's usd is what the buyer is charged, times this. */
    public static function rate(): float
    {
        $rate = (float) self::configValue('midtrans_idr_rate');

        return $rate > 0 ? $rate : 16000.0;
    }

    public static function baseUrl(): string
    {
        return self::production() ? 'https://app.midtrans.com' : 'https://app.sandbox.midtrans.com';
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
