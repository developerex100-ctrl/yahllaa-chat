<?php

declare(strict_types=1);

namespace Modules\VipCenter\Support;

use Modules\Mall\Models\Ware;
use Modules\VipCenter\Entities\VipLevel;
use Modules\VipCenter\Entities\VipWare;

/**
 * Which store ware a VIP privilege hands out: the entrance animation a VIP enters a room with, the frame around the
 * avatar, the bubble around a chat line, and so on. One ware per privilege kind, picked on the VIP Wares screen.
 */
class VipWares
{
    /**
     * The privilege kinds that hand out a ware, and the ware types each one may pick from.
     *
     * The type numbers are Modules\Mall\Enums\WareType: 4 avatar frame, 5 chat bubble, 6 entrance, 10 VIP icon,
     * 14 VIP gifts, 22 GIF image, 28 profile frame. A banner is drawn from an entrance or a GIF clip, so those two
     * kinds accept both.
     *
     * @var array<string,list<int>>
     */
    public const ITEM_PRIVILEGES = [
        'vip_icon' => [10],
        'avatar_frame' => [4],
        'profile_frame' => [28],
        'chat_bubble' => [5],
        'entrance' => [6],
        'entrance_banner' => [6, 22],
        'gift_banner' => [22, 14],
    ];

    /** @return list<Ware> the wares this privilege kind may pick from */
    public static function choices(string $kind): array
    {
        $types = self::ITEM_PRIVILEGES[$kind] ?? [];
        if ($types === []) {
            return [];
        }

        return Ware::query()
            ->where('enable', 1)
            ->whereIn('type', $types)
            ->orderBy('sort')
            ->orderBy('id')
            ->get(['id', 'type', 'name', 'title', 'show_img'])
            ->all();
    }

    /**
     * The ware picked for this privilege kind, or null when the panel left it empty. A pick saved for this very level
     * wins; the pick saved for every level (level 0) is the fallback.
     */
    public static function wareOf(string $kind, int $levelId = 0): ?Ware
    {
        $id = (int) (VipWare::query()
            ->where('privilege', $kind)
            ->whereIn('level_id', $levelId > 0 ? [$levelId, 0] : [0])
            ->orderByDesc('level_id')
            ->value('ware_id') ?? 0);
        if ($id <= 0) {
            return null;
        }

        return Ware::query()->find($id);
    }

    /** What the app reads: privilege kind => the ware to show. @return array<string,array<string,mixed>> */
    public static function map(int $levelId = 0): array
    {
        $out = [];
        $rows = VipWare::query()->where('ware_id', '>', 0)->get();
        // a pick saved for the level itself wins over the pick saved for every level
        $picked = $rows->where('level_id', $levelId)->keyBy('privilege');
        if ($levelId > 0) {
            foreach ($rows->where('level_id', 0) as $fallback) {
                if (! $picked->has($fallback->privilege)) {
                    $picked->put($fallback->privilege, $fallback);
                }
            }
        }
        if ($picked->isEmpty()) {
            return $out;
        }

        $wares = Ware::query()->whereIn('id', $picked->pluck('ware_id')->all())->get()->keyBy('id');
        foreach ($picked as $kind => $row) {
            $ware = $wares->get((int) $row->ware_id);
            if ($ware === null) {
                continue;
            }
            $out[(string) $kind] = [
                'ware_id' => (int) $ware->id,
                'type' => (int) $ware->type,
                'name' => (string) ($ware->name ?? ''),
                'image' => (string) ($ware->show_img ?? ''),
                'img1' => (string) ($ware->img1 ?? ''),
            ];
        }

        return $out;
    }

    /** The wares of every level: level id => the map above. @return array<int,array<string,array<string,mixed>>> */
    public static function mapForLevels(): array
    {
        $out = [];
        foreach (VipLevel::query()->orderBy('number')->pluck('id') as $levelId) {
            $out[(int) $levelId] = self::map((int) $levelId);
        }

        return $out;
    }
}
