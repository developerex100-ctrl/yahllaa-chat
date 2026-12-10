<?php

declare(strict_types=1);

namespace Modules\VipCenter\Http\Controllers\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Layout\Content;
use Illuminate\Http\Request;
use Modules\VipCenter\Entities\VipWare;
use Modules\VipCenter\Support\VipWares;
use Modules\VipCenter\Support\Vips;

/**
 * The VIP Wares screen: for every privilege that hands out a ware, pick the store ware a VIP gets. The entrance
 * animation is one of them, which is why the entrance SVGA is uploaded in the Store and only picked here.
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

        $picked = VipWare::query()->pluck('ware_id', 'privilege')->all();

        return $content->title('VIP Wares')->body(view('vipcenter::wares', [
            'choices' => $choices,
            'labels' => $labels,
            'picked' => $picked,
        ]));
    }

    public function save(Request $request)
    {
        $wares = $request->input('wares', []);
        if (is_array($wares)) {
            foreach (array_keys(VipWares::ITEM_PRIVILEGES) as $kind) {
                VipWare::query()->updateOrCreate(
                    ['privilege' => $kind],
                    ['ware_id' => (int) ($wares[$kind] ?? 0)]
                );
            }
        }

        if (function_exists('admin_toastr')) {
            admin_toastr(__('Saved'), 'success');
        }

        return redirect(admin_url('vip-wares'));
    }
}
