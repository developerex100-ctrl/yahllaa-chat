<?php

declare(strict_types=1);

namespace Modules\VipCenter\Http\Controllers\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Layout\Content;
use Illuminate\Http\Request;
use Modules\VipCenter\Entities\VipLevel;
use Modules\VipCenter\Entities\VipWare;
use Modules\VipCenter\Support\VipWares;
use Modules\VipCenter\Support\Vips;

/**
 * The VIP Wares screen: for every VIP level and every privilege that hands out a ware, pick the store ware that level
 * gives. A level left on "every level" follows the row at the bottom, so a single pick can serve all levels.
 */
class VipWareController extends MainController
{
    public $permission_name = 'vip-wares';

    public function index(Content $content)
    {
        $choices = [];
        $labels = [];
        foreach (array_keys(VipWares::ITEM_PRIVILEGES) as $kind) {
            $choices[$kind] = VipWares::choices($kind);
            $labels[$kind] = Vips::PRIVILEGES[$kind][0] ?? $kind;
        }

        $levels = VipLevel::query()->orderBy('number')->get(['id', 'number', 'name']);

        $picked = [];
        foreach (VipWare::query()->get(['level_id', 'privilege', 'ware_id']) as $row) {
            $picked[(int) $row->level_id][(string) $row->privilege] = (int) $row->ware_id;
        }

        return $content->title('VIP Wares')->body(view('vipcenter::wares', [
            'choices' => $choices,
            'labels' => $labels,
            'levels' => $levels,
            'picked' => $picked,
        ]));
    }

    public function save(Request $request)
    {
        $rows = $request->input('wares', []);
        if (is_array($rows)) {
            foreach ($rows as $levelId => $kinds) {
                $levelId = (int) $levelId;
                if (! is_array($kinds)) {
                    continue;
                }
                foreach (array_keys(VipWares::ITEM_PRIVILEGES) as $kind) {
                    VipWare::query()->updateOrCreate(
                        ['level_id' => $levelId, 'privilege' => $kind],
                        ['ware_id' => (int) ($kinds[$kind] ?? 0)]
                    );
                }
            }
        }

        if (function_exists('admin_toastr')) {
            admin_toastr(__('Saved'), 'success');
        }

        return redirect(admin_url('vip-wares'));
    }
}
