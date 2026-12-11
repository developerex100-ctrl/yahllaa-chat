<?php

declare(strict_types=1);

namespace Modules\Badges\Http\Controllers\Api;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Badges\Entities\Badge;
use Modules\Badges\Entities\BadgeUser;
use Modules\Badges\Services\BadgePurchase;
use Modules\Badges\Support\Badges;

/** The app's badges: every badge with whether this user holds it, and the order the user chose. */
class BadgeController extends Controller
{
    /**
     * The badges the users on screen show next to their name, keyed by user id: what the identity rows of the chat,
     * the room sheet and the profile draw. Only the badges a user switched on and that have not expired are answered.
     */
    public function identity(Request $request): JsonResponse
    {
        $raw = (string) $request->query('ids', '');
        $ids = array_slice(array_values(array_unique(array_filter(array_map('intval', preg_split('/[,\s]+/', $raw) ?: [])))), 0, 50);

        return response()->json([
            'code' => 1,
            'data' => $ids === [] ? new \stdClass() : Badges::held($ids),
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $userId = (int) ($request->user()?->id ?? 0);
        $mine = $userId > 0 ? Badges::ofUser($userId) : [];
        $held = [];
        foreach ($mine as $row) {
            $held[$row['id']] = true;
        }

        $all = Badge::query()
            ->orderByDesc('priority')
            ->orderBy('name')
            ->get(['id', 'name', 'image', 'image_type', 'priority', 'aspect', 'default_days', 'price', 'for_sale', 'prize_source'])
            ->map(fn (Badge $badge): array => [
                'id' => (int) $badge->id,
                'name' => (string) $badge->name,
                'image' => (string) (getImagePath((string) $badge->image) ?? ''),
                'image_type' => (string) $badge->image_type,
                'priority' => (int) $badge->priority,
                'aspect' => (float) ($badge->aspect ?: 1),
                'default_days' => (int) $badge->default_days,
                'price' => (int) $badge->price,
                'for_sale' => (bool) $badge->for_sale,
                'source' => (string) ($badge->prize_source ?? ''),
                'held' => isset($held[(int) $badge->id]),
            ])
            ->values()
            ->all();

        return response()->json(['code' => 1, 'data' => ['all' => $all, 'mine' => $mine]]);
    }

    /** Saves which badges the user shows and in what order: {order: [ids], hidden: [ids]} */
    public function wear(Request $request): JsonResponse
    {
        $userId = (int) ($request->user()?->id ?? 0);
        if ($userId <= 0) {
            return response()->json(['code' => 0, 'message' => 'unauthorized'], 401);
        }

        $order = array_values(array_filter(array_map('intval', (array) $request->input('order', []))));
        $hidden = array_values(array_filter(array_map('intval', (array) $request->input('hidden', []))));

        if (count($order) > 8) {
            return response()->json(['code' => 0, 'message' => 'at most 8 badges'], 422);
        }

        $rows = BadgeUser::query()->where('user_id', $userId)->get()->keyBy('badge_id');
        $position = 0;
        foreach ($order as $badgeId) {
            $row = $rows->get($badgeId);
            if ($row === null) {
                continue;
            }
            $row->position = $position++;
            $row->shown = ! in_array($badgeId, $hidden, true);
            $row->save();
        }
        foreach ($hidden as $badgeId) {
            $row = $rows->get($badgeId);
            if ($row !== null) {
                $row->shown = false;
                $row->save();
            }
        }

        return response()->json(['code' => 1, 'data' => Badges::ofUser($userId)]);
    }

    /** Buys a badge from the store with coins: {badge_id, days?} */
    public function buy(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user === null) {
            return response()->json(['code' => 0, 'message' => 'unauthorized'], 401);
        }

        $badgeId = (int) $request->input('badge_id', 0);
        $days = $request->filled('days') ? max(0, (int) $request->input('days')) : null;
        $result = app(BadgePurchase::class)->buy($user, $badgeId, $days);

        return response()->json(
            ['code' => $result['ok'] ? 1 : 0, 'message' => $result['message'], 'data' => ['expires_at' => $result['expires_at'] ?? null]],
            $result['ok'] ? 200 : 422
        );
    }
}
