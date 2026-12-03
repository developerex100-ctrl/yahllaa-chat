<?php

namespace Modules\GamesUtd\Http\Controllers\Web;

use App\Admin\Controllers\MainController;
use Encore\Admin\Auth\Permission;
use Encore\Admin\Facades\Admin;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Redirect;
use Modules\GamesUtd\Services\GameProviderSettingService;

/**
 * The games provider's settings form (the card on the settings page posts here). It was `gameSettings` on the games catalogue
 * controller; the provider is the add-on's, so the form is too. The permission is the catalogue's (`edit-games`).
 */
class GameProviderSettingController extends MainController
{
    public $permission_name = 'games';

    public function save(Request $request)
    {
        if (!Admin::user()->can('*')) Permission::check('edit-' . $this->permission_name);

        $saved = GameProviderSettingService::save($request);
        if ($saved instanceof \Illuminate\Http\RedirectResponse) {
            return $saved;
        }

        $redirectUrl = url(config('admin.route.prefix') . '/settings');

        if ($request->has('current_tab')) {
            $redirectUrl .= '?tab=' . $request->current_tab;
            if ($request->has('inner_tab_type')) {
                $redirectUrl .= '&type=' . $request->inner_tab_type;
            }
        } elseif ($request->has('redirect_to')) {
            return Redirect::to($request->redirect_to);
        }

        return redirect($redirectUrl);
    }
}
