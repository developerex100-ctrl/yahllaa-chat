<?php

declare(strict_types=1);

namespace Modules\Badges\Http\Controllers\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Illuminate\Support\Carbon;
use Modules\Badges\Entities\Badge;
use Modules\Badges\Entities\BadgeUser;

/** Giving a badge by hand and the history of every badge given. */
class BadgeUserController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'badge-users';

    public function index(Content $content)
    {
        return $content->title(__('badges::feature.history'))->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title(__('badges::feature.dedicate'))->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title(__('badges::feature.dedicate'))->body($this->form()->edit($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new BadgeUser());

        $grid->id(__('ID'));
        $grid->column('user_id', __('User ID'));
        $grid->column('badge.name', __('Badge'));
        $grid->column('source', __('How it was received'));
        $grid->column('given_at', __('Given at'));
        $grid->column('expires_at', __('Ends'))->display(fn () => $this->expires_at ? $this->expires_at->toDateTimeString() : __('Forever'));
        $grid->column('shown', __('Shown'))->display(fn () => $this->shown ? __('Yes') : __('No'));

        $grid->model()->orderByDesc('id');
        $grid->filter(function (Grid\Filter $filter): void {
            $filter->equal('user_id', __('User ID'));
            $filter->equal('badge_id', __('Badge'))->select(Badge::query()->pluck('name', 'id'));
            $filter->equal('source', __('How it was received'));
        });
        $grid->disableExport();
        $this->extendGrid($grid);

        return $grid;
    }

    protected function form()
    {
        $form = new Form(new BadgeUser());

        $form->number('user_id', __('User ID'))->required()->min(1)->help(__('The ID the user sees in the app.'));
        $form->select('badge_id', __('Badge'))->options(Badge::query()->orderByDesc('priority')->pluck('name', 'id'))->required();
        $form->number('days', __('Days'))->min(0)->help(__('Leave empty to use the badge store days. 0 = forever.'));
        $form->ignore(['days']);

        $form->saving(function (Form $form): void {
            $raw = request('days');
            $now = Carbon::now();
            // empty = the badge's own store days; a number (0 = forever) = what the admin typed
            $days = ($raw === null || $raw === '')
                ? (int) (Badge::query()->whereKey((int) request('badge_id'))->value('default_days') ?? 0)
                : (int) $raw;

            /** @var BadgeUser $model */
            $model = $form->model();
            $model->source = 'admin';
            $model->given_at = $model->given_at ?? $now;
            $model->expires_at = $days > 0 ? $now->copy()->addDays($days) : null;

            // A badge the user already holds is extended, not inserted twice.
            $existing = BadgeUser::query()
                ->where('user_id', (int) $model->user_id)
                ->where('badge_id', (int) $model->badge_id)
                ->first();
            if ($existing !== null) {
                if ($days <= 0 || $existing->expires_at === null) {
                    $existing->expires_at = null;
                } else {
                    $base = $existing->expires_at->greaterThan($now) ? $existing->expires_at : $now->copy();
                    $existing->expires_at = $base->addDays($days);
                }
                $existing->source = 'admin';
                $existing->shown = true;
                $existing->save();

                $model->id = $existing->id;
                $model->exists = true;
            }
        });

        $form->tools(function (Form\Tools $tools): void {
            $tools->disableView();
        });

        return $form;
    }
}
