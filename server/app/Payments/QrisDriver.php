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
 * QRIS top up through Midtrans, shown on our own payment page.
 *
 * The app buys a coin package the ordinary way (coins/buyCoins): the core writes the pending
 * coin_logs row and asks this driver to start the payment. The driver opens a Midtrans QRIS
 * charge for that row, keeps the QR, and answers the address of our own page
 * (/pay/<coin_logs id>) — the app opens it in the browser, so the buyer sees Yahllaa Chat and
 * not the merchant name of the Midtrans account.
 *
 * Midtrans then calls /api/qris/notification, and the settlement credits the coins through
 * PaymentTrait::webhookPayment: the same claim, ledger line and charge level every other
 * gateway uses, idempotent on coin_logs.trx. The page also asks Midtrans itself, so a payment
 * still lands when the notification never arrives.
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

        $coinLogId = (int) $order->getKey();
        $orderId = 'QRIS-' . $coinLogId;

        $response = Http::withBasicAuth(self::serverKey(), '')
            ->acceptJson()
            ->timeout(25)
            ->post(self::apiBase() . '/v2/charge', [
                'payment_type' => 'qris',
                'transaction_details' => [
                    'order_id' => $orderId,
                    'gross_amount' => $amount,
                ],
                'qris' => ['acquirer' => 'gopay'],
            ]);

        $body = $response->json() ?: [];
        $qrString = (string) ($body['qr_string'] ?? '');

        if ($qrString === '') {
            Log::warning('qris charge refused', ['order' => $orderId, 'body' => $body]);

            return Common::apiResponse(false, self::refusalMessage($body), null, 422);
        }

        $qrUrl = '';
        foreach (($body['actions'] ?? []) as $action) {
            if (($action['name'] ?? '') === 'generate-qr-code') {
                $qrUrl = (string) ($action['url'] ?? '');
            }
        }

        QrisCharge::put($coinLogId, [
            'order_id' => $orderId,
            'user_id' => (int) $order->user_id,
            'coins' => (int) $coin->coin,
            'amount' => $amount,
            'qr_string' => $qrString,
            'qr_url' => $qrUrl,
            'status' => 'pending',
            'expires_at' => (string) ($body['expiry_time'] ?? ''),
        ]);

        return Common::apiResponse(true, '', url('/pay/' . $coinLogId));
    }

    /**
     * What to tell the buyer when Midtrans refuses the charge. The app shows this sentence as it
     * is, so it names the real reason instead of an HTTP number: a closed channel, a dead key, or
     * Midtrans's own words.
     *
     * @param  array<string,mixed>  $body
     */
    private static function refusalMessage(array $body): string
    {
        $code = (string) ($body['status_code'] ?? '');
        $message = (string) ($body['status_message'] ?? '');

        if ($code === '402' || stripos($message, 'not activated') !== false) {
            return 'Kanal QRIS belum aktif di Midtrans. Hubungi Midtrans untuk mengaktifkannya.';
        }

        if ($code === '401' || stripos($message, 'unauthorized') !== false) {
            return 'Kunci Midtrans ditolak. Periksa Server Key di pengaturan.';
        }

        if ($message !== '') {
            return 'Midtrans menolak pembayaran: ' . $message;
        }

        return 'QRIS sedang tidak tersedia. Coba lagi sebentar lagi.';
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

    public static function apiBase(): string
    {
        return self::production() ? 'https://api.midtrans.com' : 'https://api.sandbox.midtrans.com';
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
