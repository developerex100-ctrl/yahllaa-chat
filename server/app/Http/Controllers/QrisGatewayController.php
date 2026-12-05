<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Payments\QrisCharge;
use App\Payments\QrisDriver;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Modules\PaymentGateways\Traits\PaymentTrait;

/**
 * Midtrans calls this after a QRIS payment. Nothing is trusted but the signature:
 * sha512(order_id . status_code . gross_amount . server_key).
 *
 * A settled order is credited by the one path every gateway uses (PaymentTrait::webhookPayment):
 * it claims the pending coin_logs row by its id, credits once, and answers "already paid" on a
 * repeat, so Midtrans may call as often as it likes.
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
            return response()->json(['ok' => false, 'message' => 'incomplete'], 400);
        }

        $expected = hash('sha512', $orderId . $statusCode . $gross . QrisDriver::serverKey());

        if (! hash_equals($expected, $signature)) {
            return response()->json(['ok' => false, 'message' => 'bad signature'], 403);
        }

        $paid = in_array($transactionStatus, ['settlement', 'capture'], true)
            && ! in_array($fraudStatus, ['deny', 'challenge'], true);

        if (! $paid) {
            return response()->json(['ok' => true, 'credited' => false]);
        }

        $coinLogId = (int) str_replace('QRIS-', '', $orderId);

        if ($coinLogId <= 0) {
            return response()->json(['ok' => false, 'message' => 'unknown order'], 404);
        }

        $answer = $this->webhookPayment($coinLogId, QrisDriver::TYPE);
        QrisCharge::markPaid($coinLogId);

        return $answer;
    }
}
