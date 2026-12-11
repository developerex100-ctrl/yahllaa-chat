<?php

declare(strict_types=1);

namespace Modules\VipCenter\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Modules\VipCenter\Entities\UserVip;
use Modules\VipCenter\Services\VipPurchase;
use Modules\VipCenter\Support\Vips;
use Modules\VipCenter\Support\VipWares;

/** The app's VIP: the levels on sale, what this user owns, and switching one on or off. */
class VipController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $userId = (int) ($request->user()?->id ?? 0);

        $levels = array_map(fn ($level): array => [
            'id' => (int) $level->id,
            'number' => (int) $level->number,
            'name' => (string) $level->name,
            'image' => (string) $level->image,
            'background' => (string) $level->background,
            'color_page' => (string) $level->color_page,
            'color_gold' => (string) $level->color_gold,
            'color_light' => (string) $level->color_light,
            'price' => (int) $level->price,
            'days' => (int) $level->days,
            'pin_chats' => (int) $level->pin_chats,
            'privileges' => $level->privilegeList(),
        ], Vips::levels());

        return response()->json([
            'code' => 1,
            'data' => [
                'levels' => $levels,
                'mine' => $userId > 0 ? Vips::ofUser($userId) : [],
                'active' => $userId > 0 ? Vips::activeOf($userId) : null,
                'wares' => VipWares::map(),
                'wares_by_level' => VipWares::mapForLevels(),
                'privileges' => array_map(
                    fn (string $kind, array $meta): array => ['kind' => $kind, 'name' => $meta[0], 'feature' => $meta[1]],
                    array_keys(Vips::PRIVILEGES),
                    array_values(Vips::PRIVILEGES)
                ),
            ],
        ]);
    }

    /** {level_id, quantity?, to_user_id?} */
    public function buy(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user === null) {
            return response()->json(['code' => 0, 'message' => 'unauthorized'], 401);
        }

        $levelId = (int) $request->input('level_id', 0);
        $quantity = (int) $request->input('quantity', 1);
        $toId = (int) $request->input('to_user_id', 0);
        $giftTo = $toId > 0 ? User::query()->find($toId) : null;
        if ($toId > 0 && $giftTo === null) {
            return response()->json(['code' => 0, 'message' => 'no such user'], 422);
        }

        $result = app(VipPurchase::class)->buy($user, $levelId, $quantity, $giftTo);

        return response()->json(
            ['code' => $result['ok'] ? 1 : 0, 'message' => $result['message'], 'data' => ['count' => $result['count'] ?? 0]],
            $result['ok'] ? 200 : 422
        );
    }

    /** {id} one of the user's own VIPs, switched on. */
    public function activate(Request $request): JsonResponse
    {
        $userId = (int) ($request->user()?->id ?? 0);
        if ($userId <= 0) {
            return response()->json(['code' => 0, 'message' => 'unauthorized'], 401);
        }
        $result = Vips::activate($userId, (int) $request->input('id', 0));

        return response()->json(
            ['code' => $result['ok'] ? 1 : 0, 'message' => $result['message'], 'data' => ['mine' => Vips::ofUser($userId)]],
            $result['ok'] ? 200 : 422
        );
    }

    /** Switches the running VIP off. */
    public function stop(Request $request): JsonResponse
    {
        $userId = (int) ($request->user()?->id ?? 0);
        if ($userId <= 0) {
            return response()->json(['code' => 0, 'message' => 'unauthorized'], 401);
        }
        Vips::stop($userId);

        return response()->json(['code' => 1, 'message' => 'VIP is off', 'data' => ['mine' => Vips::ofUser($userId)]]);
    }

    /** {id, to_user_id}: an unused VIP goes to a friend, items and all. */
    public function gift(Request $request): JsonResponse
    {
        $userId = (int) ($request->user()?->id ?? 0);
        if ($userId <= 0) {
            return response()->json(['code' => 0, 'message' => 'unauthorized'], 401);
        }
        $toId = (int) $request->input('to_user_id', 0);
        $row = UserVip::query()->where('user_id', $userId)->whereKey((int) $request->input('id', 0))->first();
        if ($row === null) {
            return response()->json(['code' => 0, 'message' => 'you do not own this VIP'], 422);
        }
        if ($row->used_at !== null) {
            return response()->json(['code' => 0, 'message' => 'this VIP has already started'], 422);
        }
        if ($toId <= 0 || $toId === $userId || User::query()->find($toId) === null) {
            return response()->json(['code' => 0, 'message' => 'pick another user'], 422);
        }

        $row->user_id = $toId;
        $row->gifted_by = $userId;
        $row->source = 'gift';
        $row->save();

        return response()->json(['code' => 1, 'message' => 'VIP sent', 'data' => ['mine' => Vips::ofUser($userId)]]);
    }
}
