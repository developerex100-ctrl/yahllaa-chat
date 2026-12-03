<?php

namespace Modules\Games\Tests\Feature\Admin;

use Modules\AgencyApp\Http\Controllers\Admin\AgencyController as AdminAgencyController;
use Modules\Gifts\Http\Controllers\Web\GiftController;
use App\Models\Admin;
use Encore\Admin\Facades\Admin as AdminFacade;
use Encore\Admin\Form;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\TestCase;

/**
 * voice-room/meow-live-backend#140.
 *
 * laravel-admin's Field::getValidator() returns early when the field's key is
 * not in the request, so `required` never runs for a field that was simply not
 * sent. On an update that is what inline switches rely on; on a CREATE it means
 * a POST with no fields at all passes validation and inserts a row with every
 * mandatory column NULL (measured on the shipping-agency screen in #139). A
 * field declared ->required() only carries the HTML attribute and no server
 * rule at all, so a hand-written POST skipped it the same way.
 *
 * The guard (App\Admin\Support\RequiredOnCreate, attached to every Form)
 * treats a field as mandatory on create when it carries the `required` rule or
 * the `required` attribute, and refuses the store when its key is absent or
 * its value is blank (null after ConvertEmptyStringsToNull, [null] from a
 * multi-value input, an empty file input). Updates, and therefore inline
 * switches and x-editable, are untouched.
 */
class RequiredFieldsAreRequiredOnCreateTest extends TestCase
{
    use DatabaseTransactions;
    use ProvisionsAdminRbac;
    use \Modules\Games\Tests\Support\RequiresFeatures;

    protected function setUp(): void
    {
        parent::setUp();
        // a fresh install leaves these switches closed and the panel refuses their screens then; these tests are about the open features
        \App\Models\AppFeature::query()->updateOrCreate(['slug' => 'gifts'], ['status' => 1, 'name' => 'gifts']);
        \Illuminate\Support\Facades\Cache::forget('app_feature_status_gifts');
        // the agencies' create screens answer 403 while the host-agency cache entry (set at boot from the settings) is not '1'
        \Illuminate\Support\Facades\Cache::put('host_agency', 1);

        DB::table('admin_users')->where('type', 'bd')->where('default', 1)->update(['default' => 0]);
    }

    private function login(string $type, array $attrs = []): int
    {
        $id = DB::table('admin_users')->insertGetId(array_merge([
            'email' => 'nour140-' . uniqid(), 'password' => bcrypt('x'), 'name' => 'nour', 'type' => $type,
            'created_at' => now(), 'updated_at' => now(),
        ], $attrs));
        DB::table('admin_role_users')->insert([
            'role_id' => $this->adminRoleId('administrator'), 'user_id' => $id,
            'created_at' => now(), 'updated_at' => now(),
        ]);
        \Illuminate\Support\Facades\Auth::shouldUse('admin');
        AdminFacade::guard()->login(Admin::find($id));

        return $id;
    }

    /**
     * The portal controllers build forms that pin the tenant (PortalScope::pinnedRoot(): no tree root is a 403), so the scan builds them as
     * the root account of their own portal - a country manager with a country, a region manager over one, a BD - and every other form as the platform admin.
     *
     * @return array<string, int> actor => admin_users id
     */
    private function actors(): array
    {
        $country = DB::table('countries')->insertGetId(['name' => 'nour140-actor-' . uniqid(), 'created_at' => now(), 'updated_at' => now()]);
        $actors = ['admin' => $this->login('admin')];
        $actors['country'] = $this->login('country', ['country_id' => $country]);
        $actors['region'] = $this->login('region', ['country_id' => 0]);
        // the BD portal's form pins the signed-in BD (PortalScope::pinnedOwnerId(): a scope that is not a BD's is a 403), so it is built as a BD
        $actors['bd'] = $this->login('bd', ['country_id' => $country]);
        $region = DB::table('regions')->insertGetId(['name' => 'nour140-region-' . uniqid(), 'manager_id' => $actors['region'], 'created_at' => now(), 'updated_at' => now()]);
        DB::table('region_countries')->insert(['region_id' => $region, 'country_id' => $country, 'created_at' => now(), 'updated_at' => now()]);
        Admin::flushAllCachedPermissions();

        return $actors;
    }

    private function actAs(int $adminId): void
    {
        \Illuminate\Support\Facades\Auth::shouldUse('admin');
        AdminFacade::guard()->login(Admin::findOrFail($adminId));
    }

    private function postStore(string $uri, array $data, callable $store)
    {
        $request = \Illuminate\Http\Request::create($uri, 'POST', $data);
        $request->setRouteResolver(fn () => Route::getRoutes()->match($request));
        app()->instance('request', $request);

        try {
            return $store();
        } catch (\Throwable $e) {
            return $e;
        }
    }

    private function assertRefusedWithErrorsOn(array $columns, $response, string $table, int $before): void
    {
        $this->assertFalse(DB::table($table)->where('id', '>', $before)->exists(), "an empty POST must not insert into {$table}");
        $this->assertInstanceOf(
            \Illuminate\Http\RedirectResponse::class,
            $response,
            'a refusal is a form error - got ' . (is_object($response) ? get_class($response) . ($response instanceof \Throwable ? ': ' . $response->getMessage() : '') : gettype($response))
        );
        $errors = $response->getSession()?->get('errors');
        $this->assertNotNull($errors, 'the form must say which fields are missing');
        foreach ($columns as $column) {
            $this->assertTrue($errors->has($column), "missing error for {$column}: " . json_encode($errors->toArray()));
        }
    }

    public function test_an_empty_post_creates_no_shipping_agency(): void
    {
        $this->requireFeatures('AdminPositions', 'PaymentGateways', 'AgencyApp');
        $country = DB::table('countries')->insertGetId(['name' => 'nour-c-' . uniqid(), 'created_at' => now(), 'updated_at' => now()]);
        $this->login('admin');
        $before = (int) DB::table('agencies')->max('id');

        $response = $this->postStore('/admin/charge-agencies', [], fn () => app(\Modules\AgencyApp\Http\Controllers\Admin\AppearChargerAgencyController::class)->store());

        $this->assertRefusedWithErrorsOn(['app_owner_id', 'name'], $response, 'agencies', $before);
    }

    public function test_an_empty_post_creates_no_host_agency(): void
    {
        $this->requireFeatures('AgencyApp');
        $this->login('admin');
        $before = (int) DB::table('agencies')->max('id');

        $response = $this->postStore('/admin/agencies', [], fn () => app(AdminAgencyController::class)->store());

        $this->assertRefusedWithErrorsOn(['bd_id', 'app_owner_id', 'name'], $response, 'agencies', $before);
    }

    public function test_an_empty_post_creates_no_gift(): void
    {
        $this->requireFeatures('Gifts');
        $this->login('admin');
        $before = (int) DB::table('gifts')->max('id');

        $response = $this->postStore('/admin/gifts', [], fn () => app(GiftController::class)->store());

        // the gift form asks for the name and the price only: the animation and its type became optional on 2026-11-08 (gifts 1.2.107, "only the name required"), the price required in 1.2.135
        $this->assertRefusedWithErrorsOn(['name', 'price'], $response, 'gifts', $before);
    }

    // test_a_blank_diamonds_threshold_creates_no_target: TargetController's form is gone (the agencies split, card 6); the target page
    // refuses a blank threshold itself (AgencyTargetSettingsPageTest::test_thresholds_must_grow_and_amounts_must_be_money).

    /** An empty file input arrives as a present key with no file. */
    public function test_an_empty_required_file_input_creates_no_charisma_level(): void
    {
        $this->requireFeatures('Charizma');
        $this->login('admin');
        $before = (int) DB::table('charisma_levels')->max('id');
        $level = random_int(900000, 999999);

        $request = \Illuminate\Http\Request::create('/admin/charisma-levels', 'POST', ['level' => (string) $level, 'points' => (string) $level], [], [
            'image' => ['name' => '', 'type' => '', 'tmp_name' => '', 'error' => UPLOAD_ERR_NO_FILE, 'size' => 0],
        ]);
        $this->assertTrue(array_key_exists('image', $request->all()), 'precondition: the empty file input is a present key');
        $request->setRouteResolver(fn () => Route::getRoutes()->match($request));
        app()->instance('request', $request);

        try {
            $response = app(\Modules\Charizma\Admin\Controllers\CharismaLevelController::class)->store();
        } catch (\Throwable $e) {
            $response = $e;
        }

        $this->assertRefusedWithErrorsOn(['image'], $response, 'charisma_levels', $before);
    }

    /** An untouched multiple select posts its hidden `col[]=`, i.e. [null]. */
    public function test_an_untouched_required_multiple_select_is_blank(): void
    {
        $this->login('admin');
        app()->instance('request', \Illuminate\Http\Request::create('/admin/questions', 'POST'));

        $form = new Form(new class extends \Illuminate\Database\Eloquent\Model { protected $table = 'questions'; });
        $form->multipleSelect('tags', 'tags')->options(['a' => 'a'])->required();

        $blank = $form->validationMessages(['tags' => [null]]);
        $this->assertTrue($blank && $blank->has('tags'), 'a [null] multiple select must fail required');

        $chosen = $form->validationMessages(['tags' => [null, 'a']]);
        $this->assertTrue(!$chosen || !$chosen->has('tags'), 'a chosen option must pass');
    }

    /** A field's own `required` message survives the create guard, and stays on that field. */
    public function test_a_fields_custom_required_message_is_kept_on_create(): void
    {
        $this->login('admin');
        app()->instance('request', \Illuminate\Http\Request::create('/admin/questions', 'POST'));

        $form = new Form(new class extends \Illuminate\Database\Eloquent\Model { protected $table = 'questions'; });
        $form->text('question', 'question')->rules('required', ['required' => 'nour140 custom question message']);
        $form->text('answer', 'answer')->required();

        $bag = $form->validationMessages([]);

        $this->assertNotFalse($bag);
        $this->assertSame(['nour140 custom question message'], $bag->get('question'));
        $this->assertTrue($bag->has('answer'));
        $this->assertNotContains('nour140 custom question message', $bag->get('answer'));
    }

    /**
     * One column as the parent in two branches (OfficialMessageController has
     * sub_feature under agency, users, BDs, ...). Each group is judged by the
     * field that opened it, not by the first field of that column.
     */
    public function test_a_column_that_is_a_parent_in_two_branches_is_judged_per_branch(): void
    {
        $this->login('admin');
        app()->instance('request', \Illuminate\Http\Request::create('/admin/questions', 'POST'));

        $form = new Form(new class extends \Illuminate\Database\Eloquent\Model { protected $table = 'questions'; });
        $form->select('kind', 'kind')->options(['a' => 'a', 'b' => 'b'])
            ->when('a', function (Form $form) {
                $form->select('sub', 'sub')->options(['x' => 'x', 'y' => 'y'])
                    ->when('x', fn (Form $form) => $form->text('ax', 'ax')->rules('required'))
                    ->when('y', fn (Form $form) => $form->text('ay', 'ay')->rules('required'));
            })
            ->when('b', function (Form $form) {
                $form->select('sub', 'sub')->options(['y' => 'y'])
                    ->when('y', fn (Form $form) => $form->text('by', 'by')->rules('required'));
            });

        $cases = [
            [['kind' => 'b', 'sub' => 'y'], ['by']],
            [['kind' => 'a', 'sub' => 'y'], ['ay']],
            [['kind' => 'a', 'sub' => 'x'], ['ax']],
            [['kind' => 'b', 'sub' => 'x'], []],
        ];
        foreach ($cases as [$input, $expected]) {
            $this->assertSame($expected, \App\Admin\Support\RequiredOnCreate::mandatoryColumns($form, $input), json_encode($input));

            $bag = $form->validationMessages($input);
            foreach (['ax', 'ay', 'by'] as $column) {
                $this->assertSame(
                    in_array($column, $expected, true),
                    $bag !== false && $bag->has($column),
                    json_encode($input) . " error on {$column}"
                );
            }
        }
    }

    /** Reverse risk: a chosen file satisfies `required`. */
    public function test_an_uploaded_file_satisfies_a_required_file_field(): void
    {
        $this->requireFeatures('Charizma');
        $this->login('admin');
        \Illuminate\Support\Facades\Storage::fake(config('admin.upload.disk'));
        $level = random_int(900000, 999999);

        $request = \Illuminate\Http\Request::create('/admin/charisma-levels', 'POST', ['level' => (string) $level, 'points' => (string) $level], [], [
            'image' => \Illuminate\Http\UploadedFile::fake()->image('badge.png'),
        ]);
        $request->setRouteResolver(fn () => Route::getRoutes()->match($request));
        app()->instance('request', $request);

        $form = (new \ReflectionMethod(\Modules\Charizma\Admin\Controllers\CharismaLevelController::class, 'form'))->invoke(app(\Modules\Charizma\Admin\Controllers\CharismaLevelController::class));
        $messages = $form->validationMessages($request->all());
        $this->assertTrue(!$messages || !$messages->has('image'), 'an uploaded file must pass: ' . json_encode($messages ? $messages->toArray() : []));

        app(\Modules\Charizma\Admin\Controllers\CharismaLevelController::class)->store();

        $this->assertTrue(DB::table('charisma_levels')->where('level', $level)->whereNotNull('image')->exists());
    }

    /** Reverse risk: a complete create still goes through. */
    public function test_a_complete_shipping_agency_create_still_saves(): void
    {
        $this->requireFeatures('AdminPositions', 'PaymentGateways', 'AgencyApp');
        $country = DB::table('countries')->insertGetId(['name' => 'nour-c-' . uniqid(), 'created_at' => now(), 'updated_at' => now()]);
        $this->login('admin');
        $owner = DB::table('users')->insertGetId(['name' => 'nour-u-' . uniqid(), 'uid' => random_int(1000000, 9999999), 'country_id' => $country, 'created_at' => now(), 'updated_at' => now()]);
        $name = 'nour140-ship-' . uniqid();

        $this->postStore('/admin/charge-agencies', ['app_owner_id' => (string) $owner, 'name' => $name], fn () => app(\Modules\AgencyApp\Http\Controllers\Admin\AppearChargerAgencyController::class)->store());

        $this->assertTrue(DB::table('agencies')->where('name', $name)->where('app_owner_id', $owner)->exists());
    }

    /** Reverse risk: an update that sends one column (the inline switch) is not a create. */
    public function test_an_inline_update_is_not_held_to_create_requirements(): void
    {
        $this->requireFeatures('AdminPositions', 'PaymentGateways', 'AgencyApp');
        $country = DB::table('countries')->insertGetId(['name' => 'nour-c-' . uniqid(), 'created_at' => now(), 'updated_at' => now()]);
        // a country or region account only reads the charge agencies since 2026-11-05 (payment_gateways 1.8.2): the inline switch is the platform admin's
        $this->login('admin');
        $owner = DB::table('users')->insertGetId(['name' => 'nour-u-' . uniqid(), 'uid' => random_int(1000000, 9999999), 'country_id' => $country, 'created_at' => now(), 'updated_at' => now()]);
        $id = DB::table('agencies')->insertGetId(['name' => 'nour140-sw', 'type' => 2, 'coins' => 0, 'is_frozen' => 0, 'status' => 1, 'app_owner_id' => $owner, 'country_id' => $country, 'created_at' => now(), 'updated_at' => now()]);

        $request = \Illuminate\Http\Request::create('/admin/charge-agencies/' . $id, 'PUT', ['is_frozen' => '1', '_edit_inline' => 'true']);
        $request->setRouteResolver(fn () => Route::getRoutes()->match($request));
        app()->instance('request', $request);
        app(\Modules\AgencyApp\Http\Controllers\Admin\AppearChargerAgencyController::class)->update($id);

        $this->assertSame(1, (int) DB::table('agencies')->where('id', $id)->value('is_frozen'));
    }

    /**
     * Ratchet over every admin screen with a store route: build its form as a
     * create would, and both an absent and a blank input must fail on every
     * field the form declares mandatory. A form the scan cannot build or
     * validate fails the test by name.
     */
    public function test_every_create_form_refuses_an_empty_input_on_its_mandatory_fields(): void
    {
        $this->requireFeatures('AdminPositions', 'Bd', 'AgencyApp', 'Gifts');
        $actors = $this->actors();

        $checked = 0;
        $withMandatory = 0;
        $unenforced = [];
        $skipped = [];
        $seen = [];
        $branchForms = 0;
        $branchesWithMandatory = 0;
        $branchUnenforced = [];
        $hiddenDemanded = [];

        foreach (Route::getRoutes() as $route) {
            $action = $route->getAction('controller');
            if (!in_array('POST', $route->methods(), true) || !is_string($action) || !str_ends_with($action, '@store')) {
                continue;
            }

            $class = ltrim(explode('@', $action)[0], '\\');
            if (isset($seen[$class]) || !class_exists($class) || !method_exists($class, 'form')) {
                continue;
            }
            $seen[$class] = true;
            $this->actAs(match (true) {
                // the country carousel moved from AdminPositions to Banners (2.2.0, 2026-11-12) and still pins the signed-in country
                str_starts_with($class, 'Modules\\AdminPositions\\Country\\'), str_starts_with($class, 'Modules\\Banners\\Admin\\Controllers\\Country') => $actors['country'],
                str_starts_with($class, 'Modules\\AdminPositions\\Region\\') => $actors['region'],
                str_starts_with($class, 'App\\Bd\\'), str_starts_with($class, 'Modules\\Bd\\Http\\Controllers\\Portal\\') => $actors['bd'],
                default => $actors['admin'],
            });

            // The store request as the router hands it over: several forms
            // read request()->route() (Form::isCreating, create-only fields).
            $request = \Illuminate\Http\Request::create('/' . ltrim($route->uri(), '/'), 'POST', []);
            $route->bind($request);
            $request->setRouteResolver(fn () => $route);
            app()->instance('request', $request);

            try {
                $formMethod = new \ReflectionMethod($class, 'form');
                $formMethod->setAccessible(true);
                $form = $formMethod->invoke(app($class));
            } catch (\Throwable $e) {
                $skipped[$class] = get_class($e) . ': ' . $e->getMessage();
                continue;
            }

            if (!$form instanceof Form) {
                continue;
            }
            $checked++;

            try {
                $this->checkBranches($class, $form, $branchesWithMandatory, $branchUnenforced, $hiddenDemanded) && $branchForms++;
            } catch (\Throwable $e) {
                $skipped[$class] = 'branches: ' . get_class($e) . ': ' . $e->getMessage();
            }

            try {
                $mandatory = \App\Admin\Support\RequiredOnCreate::mandatoryColumns($form);
                if ($mandatory === []) {
                    continue;
                }
                $withMandatory++;

                // Blank as a browser sends it after ConvertEmptyStringsToNull:
                // null for a scalar input, [null] for a multi-value one
                // (laravel-admin renders a hidden `col[]` next to it).
                $blank = [];
                foreach (\App\Admin\Support\RequiredOnCreate::mandatoryFields($form) as $field) {
                    $multi = $field instanceof \Encore\Admin\Form\Field\MultipleSelect || $field instanceof \Encore\Admin\Form\Field\Tags;
                    \Illuminate\Support\Arr::set($blank, $field->column(), $multi ? [null] : null);
                }
                $inputs = ['absent' => [], 'blank' => $blank];
                $messages = array_map(fn (array $input) => $form->validationMessages($input), $inputs);
            } catch (\Throwable $e) {
                $skipped[$class] = get_class($e) . ': ' . $e->getMessage();
                continue;
            }
            foreach ($messages as $kind => $bag) {
                foreach ($mandatory as $column) {
                    if (!$bag || !$bag->has($column)) {
                        $unenforced[] = "{$class}::{$column} ({$kind})";
                    }
                }
            }
        }

        $this->assertGreaterThan(50, $checked, 'the scan must actually build the create forms');
        $this->assertGreaterThan(20, $withMandatory, 'and find forms with mandatory fields');
        $this->assertSame([], $unenforced, "mandatory on create but an empty POST passes:\n" . implode("\n", $unenforced));
        $this->assertGreaterThanOrEqual(9, $branchForms, 'the scan must find the create forms with when() branches');
        $this->assertGreaterThanOrEqual(9, $branchesWithMandatory, 'and branches that carry mandatory fields');
        $this->assertSame([], $hiddenDemanded, "a create that picks one branch is refused on a field of a hidden branch (the browser disables those):\n" . implode("\n", $hiddenDemanded));
        $this->assertSame([], $branchUnenforced, "mandatory in the branch that was picked but a blank passes:\n" . implode("\n", $branchUnenforced));

        // A form the scan cannot build or validate is a hole in the ratchet,
        // so it fails by name instead of being passed over.
        $this->assertSame([], $skipped, 'forms the ratchet could not check');
    }

    /**
     * Every when() branch of a create form, picked one at a time the way the
     * browser submits it: the parent field carries a value that opens the
     * branch, and nothing of any other branch is sent (Form\Builder disables
     * the inputs of hidden branches on submit). The picked branch's mandatory
     * fields must fail blank; no field of a branch that stays hidden for this
     * input may be demanded.
     *
     * Branch membership is read off the form's field list here rather than
     * asked of RequiredOnCreate, so the hidden-branch check does not trust
     * the code it checks.
     *
     * @return bool whether the form has branches at all
     */
    private function checkBranches(string $class, Form $form, int &$withMandatory, array &$unenforced, array &$hiddenDemanded): bool
    {
        $groups = [];
        $outsideColumns = [];
        $open = [];
        // Fields with when() branches and the group they sit in. A group's
        // parent is the nearest earlier field of its column in the SAME
        // enclosing group: a column name alone is ambiguous when one column is
        // a parent in several branches (OfficialMessageController sub_feature).
        $parents = [];
        foreach ($form->fields() as $field) {
            if ($field instanceof \Encore\Admin\Form\Field\CascadeGroup) {
                $dependency = (fn () => $this->dependency)->call($field);
                $scope = $open === [] ? null : end($open);
                $condition = null;
                foreach (array_reverse($parents) as $parent) {
                    if ($parent['column'] === $dependency['column'] && $parent['scope'] === $scope
                        && isset($parent['conditions'][$dependency['index']])) {
                        $condition = $parent['conditions'][$dependency['index']];
                        break;
                    }
                }
                $this->assertNotNull($condition, "{$class}: no parent field found for the when() group on {$dependency['column']}");
                $key = count($groups);
                $groups[$key] = ['column' => $dependency['column'], 'condition' => $condition, 'columns' => []];
                $open[] = $key;
                continue;
            }
            if ($open !== [] && $field instanceof \Encore\Admin\Form\Field\Html
                && (fn () => $this->plain === true && $this->html === '</div>')->call($field)) {
                array_pop($open);
                continue;
            }
            if (!is_string($field->column()) || $field->column() === '') {
                continue;
            }
            $conditions = (fn () => $this->conditions ?? [])->call($field);
            if ($conditions !== []) {
                $parents[] = ['column' => $field->column(), 'scope' => $open === [] ? null : end($open), 'conditions' => $conditions];
            }
            if ($open === []) {
                $outsideColumns[$field->column()] = true;
            }
            foreach ($open as $key) {
                $groups[$key]['columns'][$field->column()] = true;
            }
        }
        if ($groups === []) {
            return false;
        }

        // Each branch picked open, and picked closed: a value that opens no
        // branch at all (e.g. `solution` on a `!= solution` branch) must not be
        // held to the fields of the branch it closed.
        $picks = [];
        foreach ($groups as $group) {
            $condition = $group['condition'];
            $picks[] = [$group['column'], $this->valueOpening($condition['operator'], $condition['value']), $group];
            $picks[] = [$group['column'], $this->valueClosing($condition['operator'], $condition['value']), null];
        }

        foreach ($picks as [$parent, $value, $group]) {
            $input = [];
            \Illuminate\Support\Arr::set($input, $parent, $value);
            $label = $class . ' [' . json_encode($input) . ']';
            $bag = $form->validationMessages($input);

            $shown = [];
            foreach ($groups as $other) {
                $opened = $other['column'] === $parent
                    && $this->opens($other['condition'], $value);
                if ($opened) {
                    $shown += $other['columns'];
                }
            }

            if ($group !== null) {
                $mandatory = array_intersect(
                    \App\Admin\Support\RequiredOnCreate::mandatoryColumns($form, $input),
                    array_keys($group['columns'])
                );
                foreach ($mandatory as $column) {
                    if (!$bag || !$bag->has($column)) {
                        $unenforced[] = "{$label}::{$column}";
                    }
                }
                if ($mandatory !== []) {
                    $withMandatory++;
                }
            }

            // The picked parent was sent, so an error on it judges its own
            // value (e.g. an in: rule), not a hidden field being demanded.
            foreach ($groups as $other) {
                foreach (array_keys($other['columns']) as $column) {
                    if ($column !== $parent && !isset($shown[$column]) && !isset($outsideColumns[$column]) && $bag && $bag->has($column)) {
                        $hiddenDemanded[$label . '::' . $column] = "{$label}::{$column}";
                    }
                }
            }
        }

        $hiddenDemanded = array_values($hiddenDemanded);

        return true;
    }

    /** Whether a picked value opens a branch; an operator not modelled here counts as opening it. */
    private function opens(array $condition, $picked): bool
    {
        $value = $condition['value'];

        return match ($condition['operator']) {
            '=' => !is_array($picked) && $picked == $value,
            '!=' => !is_array($picked) && $picked != $value,
            'in' => !is_array($picked) && in_array($picked, $value),
            'notIn' => !is_array($picked) && !in_array($picked, $value),
            default => true,
        };
    }

    private function valueClosing(string $operator, $value)
    {
        return match ($operator) {
            '!=' => $value,
            'notIn' => $value[0],
            'has', 'oneIn' => ['nour140-none-of-them'],
            'oneNotIn' => [$value[0]],
            default => 'nour140-none-of-them',
        };
    }

    private function valueOpening(string $operator, $value)
    {
        return match ($operator) {
            '=', '>=', '<=' => $value,
            'in' => $value[0],
            '!=', 'notIn' => 'nour140-none-of-them',
            '>' => is_numeric($value) ? (string) ($value + 1) : $value . 'z',
            '<' => is_numeric($value) ? (string) ($value - 1) : '',
            'has' => [$value],
            'oneIn' => [$value[0]],
            'oneNotIn' => ['nour140-none-of-them'],
        };
    }
}
