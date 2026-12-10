<?php

declare(strict_types=1);

namespace Modules\VipCenter\Http\Controllers\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Modules\VipCenter\Entities\UserVip;
use Modules\VipCenter\Entities\VipLevel;
use Modules\VipCenter\Support\Vips;

/** Giving a VIP to a user by ID: the panel's own hand, beside the app's store. */
class VipDedicateController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'vip-dedicate';

    public function index(Content $content)
    {
        return $content->title(__('vipcenter::feature.dedicate'))->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title(__('vipcenter::feature.dedicate'))->body($this->form()));
    }

    protected function grid()
    {
        $grid = new Grid(new UserVip());

        $grid->column('id', __('ID'));
        $grid->column('user_id', __('User ID'));
        $grid->column('level_id', __('Level'))->display(fn ($v) => optional(VipLevel::query()->find($v))->name ?? $v);
        $grid->column('days', __('Days'))->display(fn ($v) => (int) $v === 0 ? __('Forever') : $v);
        $grid->column('used_at', __('Started'));
        $grid->column('expires_at', __('Ends'));
        $grid->column('active', __('Running'))->display(fn ($v) => $v ? __('Yes') : __('No'));
        $grid->column('source', __('From'));

        $grid->model()->orderByDesc('id');
        $grid->disableExport();
        $grid->disableCreateButton(false);
        $grid->actions(function (Grid\Displayers\Actions $actions): void {
            $actions->disableEdit();
            $actions->disableShow();
        });
        $this->extendGrid($grid);

        return $grid;
    }

    protected function form()
    {
        $form = new Form(new UserVip());

        $form->text('user_id', __('User ID'))->required()->rules('integer|min:1');
        $form->select('level_id', __('Level'))->options(
            VipLevel::query()->orderBy('number')->get()->mapWithKeys(fn (VipLevel $l): array => [$l->id => $l->number . '. ' . $l->name])->all()
        )->required();
        $form->number('days', __('Days'))->min(0)->help(__('Leave empty to use the level\'s own duration, 0 = forever'));

        $form->saving(function (Form $form): void {
            $days = $form->days === null || $form->days === '' ? null : (int) $form->days;
            Vips::award((int) $form->user_id, (int) $form->level_id, $days, 'admin');
            // The award writes the row itself, so the form's own insert is skipped.
            $form->model()->exists = true;
        });

        return $form;
    }
}
