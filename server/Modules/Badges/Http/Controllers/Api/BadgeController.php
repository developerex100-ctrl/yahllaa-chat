<?php

declare(strict_types=1);

namespace Modules\Badges\Http\Controllers\Api;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Badges\Entities\Badge;
use Modules\Badges\Entities\BadgeUser;
use Modules\Badges\Support\Badges;

/** The app's badges: every badge with whether this user holds it, and the order the user chose. */
class BadgeController extends Controller
{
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
            ->get(['id', 'name', 'image', 'image_type', 'priority'])
            ->map(fn (Badge $badge): array => [
                'id' => (int) $badge->id,
                'name' => (string) $badge->name,
                'image' => (string) $badge->image,
                'image_type' => (string) $badge->image_type,
                'priority' => (int) $badge->priority,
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
}
