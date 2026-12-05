<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Payments\QrisCharge;
use App\Payments\QrisDriver;
use Illuminate\Contracts\View\View;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Modules\PaymentGateways\Traits\PaymentTrait;

/**
 * The page the app opens for a QRIS top up: Yahllaa Chat's own, not Midtrans's, so the buyer
 * sees our name. It shows the QR of the charge, counts the minutes down, and asks for the state
 * every few seconds — that poll also asks Midtrans directly and delivers the coins when the
 * notification never reached us, so a paid order is never left pending.
 */
final class QrisPayController extends Controller
{
    use PaymentTrait;

    public function show(int $id): View
    {
        $charge = QrisCharge::find($id);

        abort_if($charge === null, 404);

        return view('qris.pay', [
            'charge' => $charge,
            'paid' => $charge->status === 'paid',
        ]);
    }

    public function status(int $id): JsonResponse
    {
        $charge = QrisCharge::find($id);

        if ($charge === null) {
            return response()->json(['status' => 'unknown'], 404);
        }

        if ($charge->status === 'paid') {
            return response()->json(['status' => 'paid']);
        }

        try {
            $response = Http::withBasicAuth(QrisDriver::serverKey(), '')
                ->acceptJson()
                ->timeout(15)
                ->get(QrisDriver::apiBase() . '/v2/' . urlencode((string) $charge->order_id) . '/status');

            $body = $response->json() ?: [];
            $state = (string) ($body['transaction_status'] ?? '');
        } catch (\Throwable $e) {
            Log::warning('qris status check failed', ['order' => $charge->order_id, 'error' => $e->getMessage()]);

            return response()->json(['status' => 'pending']);
        }

        if (in_array($state, ['settlement', 'capture'], true)) {
            $this->webhookPayment($id, QrisDriver::TYPE);
            QrisCharge::markPaid($id);

            return response()->json(['status' => 'paid']);
        }

        if (in_array($state, ['expire', 'cancel', 'deny', 'failure'], true)) {
            return response()->json(['status' => $state]);
        }

        return response()->json(['status' => 'pending']);
    }
}
