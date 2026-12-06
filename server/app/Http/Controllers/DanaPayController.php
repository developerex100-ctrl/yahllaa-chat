<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Payments\DanaCharge;
use App\Payments\DanaDriver;
use App\Payments\QrisDynamic;
use Illuminate\Contracts\View\View;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * The page for a manual DANA QRIS top up: the owner's QRIS, the exact rupiah, and one button the
 * buyer presses once they have paid. It credits nothing itself — that is the admin's approval.
 */
final class DanaPayController extends Controller
{
    public function show(int $id): View
    {
        $charge = DanaCharge::find($id);
        $payload = DanaDriver::payload();

        abort_if($charge === null || $payload === '', 404);

        return view('qris.dana', [
            'charge' => $charge,
            'payload' => QrisDynamic::withAmount($payload, (int) round((float) $charge->amount)),
            'danaNumber' => DanaDriver::danaNumber(),
            'danaName' => DanaDriver::danaName(),
        ]);
    }

    /** The same QRIS as the page, but as data the app card can draw so it can be screenshotted. */
    public function qr(int $id): JsonResponse
    {
        $charge = DanaCharge::find($id);
        $payload = DanaDriver::payload();

        if ($charge === null || $payload === '') {
            return response()->json(['ok' => false], 404);
        }

        return response()->json([
            'ok' => true,
            'payload' => QrisDynamic::withAmount($payload, (int) round((float) $charge->amount)),
            'amount' => (int) round((float) $charge->amount),
            'name' => DanaDriver::danaName(),
            'number' => DanaDriver::danaNumber(),
        ]);
    }

    /** The buyer says they paid: the order now waits for the admin, it is not paid yet. */
    public function submit(Request $request, int $id): JsonResponse
    {
        $charge = DanaCharge::find($id);

        if ($charge === null) {
            return response()->json(['ok' => false, 'status' => 'unknown'], 404);
        }

        if (in_array($charge->status, ['paid', 'rejected'], true)) {
            return response()->json(['ok' => true, 'status' => $charge->status]);
        }

        $note = mb_substr(trim((string) $request->input('note', '')), 0, 240);

        DanaCharge::mark($id, 'waiting', $note !== '' ? $note : null);

        return response()->json(['ok' => true, 'status' => 'waiting']);
    }

    public function status(int $id): JsonResponse
    {
        $charge = DanaCharge::find($id);

        if ($charge === null) {
            return response()->json(['status' => 'unknown'], 404);
        }

        return response()->json(['status' => $charge->status]);
    }
}
