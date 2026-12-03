<?php

namespace Modules\Games\Http\Controllers\Web;

use App\Helpers\CacheHelper;
use App\Http\Controllers\Controller;
use App\Models\Config;
use Encore\Admin\Auth\Permission;
use Encore\Admin\Facades\Admin;
use Encore\Admin\Layout\Content;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Modules\Games\Support\UnlockConditions;

/**
 * Games > Game Visibility Conditions: what opens the games for a user. The conditions are the ones the installed features registered in
 * `games.unlock_conditions` (the games name none of them): each has a switch and, if it has a number, the number. The games open for a user
 * the first time he meets one and stay open.
 */
class GamesAccessSettingsController extends Controller
{
    protected $title = 'Game Visibility Conditions';
    public $permission_name = 'games-access-settings';

    public function index(Content $content)
    {
        if (!Admin::user()->can('*')) {
            Permission::check('browse-' . $this->permission_name);
        }

        $conditions = array_map(fn (array $c) => $c + [
            'enabled' => UnlockConditions::isEnabled($c['key']),
            'value' => UnlockConditions::thresholdOf($c),
        ], UnlockConditions::all());

        return $content
            ->header(__('Game Visibility Conditions'))
            ->description(__('Who Can Play'))
            ->body(view('games::admin.games_access_settings', compact('conditions')));
    }

    public function store(Request $request): RedirectResponse
    {
        if (!Admin::user()->can('*')) {
            Permission::check('edit-' . $this->permission_name);
        }

        $conditions = UnlockConditions::all();
        $rules = [];
        foreach ($conditions as $key => $c) {
            if ($c['threshold'] !== null) {
                $rules['threshold.' . $key] = ['nullable', 'integer', 'min:' . $c['threshold']['min']];
            }
        }
        $validated = $request->validate($rules);

        $values = [];
        foreach ($conditions as $key => $c) {
            $values[UnlockConditions::enabledKey($key)] = $request->boolean('enabled.' . $key) ? 1 : 0;
            if ($c['threshold'] !== null) {
                $values[$c['threshold']['config']] = (int) ($validated['threshold'][$key] ?? $c['threshold']['default']);
            }
        }

        foreach ($values as $name => $value) {
            Config::updateOrCreate(['name' => $name], ['value' => $value]);
            Cache::forget($name);
        }

        // the conditions read their numbers through Common::getConfig(), backed by the rememberForever 'all_configs' cache; per-key forgets never
        // touch it, so it is rebuilt here or the check keeps the values from before the save
        Cache::forget('all_configs');
        CacheHelper::cacheConfig();

        admin_toastr(__('Settings updated successfully!'), 'success');

        return back();
    }
}
