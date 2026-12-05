<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Payments\QrisCharge;
use App\Payments\QrisDriver;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Modules\PaymentGateways\Traits\PaymentTrait;
use Modules\Wallet\Entities\CoinLog;

/**
 * Midtrans calls this after a QRIS payment. Nothing is trusted but the signature:
 * sha512(order_id . status_code . gross_amount . server_key).
 *
 * A settled order is credited by the one path every gateway uses (PaymentTrait::webhookPayment):
 * it claims the pending coin_logs row by its id, credits once, and answers "already paid" on a
 * repeat, so Midtrans may call as often as it likes.
 *
 * Everything it does not act on is answered 200 as well, with the reason in the body: Midtrans
 * treats any other status as a delivery failure, retries, and its own "Test notification" button
 * reports a broken URL. A wrong signature credits nothing — it is logged and refused in the body.
 */
final class QrisGatewayController extends Controller
{
    use PaymentTrait;

    public function notification(Request $request): JsonResponse
    {
        $orderId = (string) $request->input('order_id', '');
        $statusCode = (string) $request->input('status_code', '');
        $gross = (string) $request->input('gross_amount', '');
        $signature = (string) $request->input('signature_key', '');
        $transactionStatus = (string) $request->input('transaction_status', '');
        $fraudStatus = (string) $request->input('fraud_status', '');

        if ($orderId === '' || $signature === '') {
            return response()->json(['ok' => false, 'message' => 'incomplete']);
        }

        $expected = hash('sha512', $orderId . $statusCode . $gross . QrisDriver::serverKey());

        if (! hash_equals($expected, $signature)) {
            Log::warning('qris notification bad signature', ['order' => $orderId]);

            return response()->json(['ok' => false, 'message' => 'bad signature']);
        }

        $paid = in_array($transactionStatus, ['settlement', 'capture'], true)
            && ! in_array($fraudStatus, ['deny', 'challenge'], true);

        if (! $paid) {
            return response()->json(['ok' => true, 'credited' => false]);
        }

        $coinLogId = (int) str_replace('QRIS-', '', $orderId);

        $known = $coinLogId > 0
            && CoinLog::query()->whereKey($coinLogId)->where('method', QrisDriver::TYPE)->exists();

        if (! $known) {
            // a signature-valid message about an order this server does not hold: Midtrans's own test
            // notification lands here. Answering 200 stops its retries; nothing is credited.
            return response()->json(['ok' => true, 'credited' => false, 'note' => 'unknown order']);
        }

        $answer = $this->webhookPayment($coinLogId, QrisDriver::TYPE);
        QrisCharge::markPaid($coinLogId);

        return $answer;
    }
}
