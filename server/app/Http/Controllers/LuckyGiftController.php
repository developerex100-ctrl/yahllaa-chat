<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Lucky\LuckyGift;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * What the app needs from the lucky gift: which gifts are lucky (to badge them) and the sender's
 * newest round (to show what they just won).
 */
final class LuckyGiftController extends Controller
{
    public function gifts(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'status' => true,
            'enabled' => LuckyGift::enabled(),
            'data' => LuckyGift::giftIds(),
        ]);
    }

    public function last(Request $request): JsonResponse
    {
        // `status` as well as `success`: the app reads either, and one key less is not worth a
        // release that silently shows nothing.
        return response()->json([
            'success' => true,
            'status' => true,
            'enabled' => LuckyGift::enabled(),
            'pool' => LuckyGift::poolBalance(),
            'data' => LuckyGift::lastRound((int) $request->user()->id),
        ]);
    }
}
