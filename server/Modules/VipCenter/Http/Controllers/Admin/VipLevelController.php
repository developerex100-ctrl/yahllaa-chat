<?php

declare(strict_types=1);

namespace Modules\VipCenter\Http\Controllers\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Encore\Admin\Show;
use Modules\VipCenter\Entities\VipLevel;
use Modules\VipCenter\Entities\UserVip;
use Modules\VipCenter\Support\Vips;

/** The VIP levels screen: the number, the look, the price, the duration and the privileges of every level. */
class VipLevelController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'vip-levels';

    public function index(Content $content)
    {
        return $content->title(__('vipcenter::feature.levels'))->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title(__('vipcenter::feature.levels'))->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title(__('vipcenter::feature.levels'))->body($this->form()->edit($id)));
    }

    public function show($id, Content $content)
    {
        return parent::show($id, $content->title(__('vipcenter::feature.levels'))->body($this->detail($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new VipLevel());

        $grid->column('number', __('Level'))->sortable();
        $grid->column('image', __('Picture'))->image('', 50);
        $grid->column('name', __('Name'));
        $grid->column('price', __('Price (coins)'))->display(fn ($v) => number_format((int) $v));
        $grid->column('days', __('Days'))->display(fn ($v) => (int) $v === 0 ? __('Forever') : $v);
        $grid->column('pin_chats', __('Extra pinned chats'));
        $grid->column('holders_count', __('Holders'));
        $grid->column('enabled', __('On sale'))->display(fn ($v) => $v ? __('Yes') : __('No'));

        $grid->model()->withCount('holders')->orderBy('number');
        $grid->disableExport();
        $this->extendGrid($grid);

        return $grid;
    }

    protected function detail($id)
    {
        $show = new Show(VipLevel::query()->findOrFail($id));

        $show->field('number', __('Level'));
        $show->field('image', __('Picture'))->image('', 120);
        $show->field('name', __('Name'));
        $show->field('price', __('Price (coins)'));
        $show->field('days', __('Days'));
        $show->field('pin_chats', __('Extra pinned chats'));
        $show->field('privileges', __('Privileges'));
        $show->field('enabled', __('On sale'));

        return $show;
    }

    protected function form()
    {
        $form = new Form(new VipLevel());

        $form->number('number', __('Level'))->required()->min(1)->help(__('One level per number'));
        $form->text('name', __('Name'))->required();
        $form->image('image', __('Level picture'))->move('vip')->help(__('The VIP badge shown beside the name'));
        $form->image('background', __('Background picture'))->move('vip');
        $form->color('color_page', __('Page background'))->default('#111111');
        $form->color('color_gold', __('Gold'))->default('#FFD700');
        $form->color('color_light', __('Light gold'))->default('#FFF3B0');
        $form->number('price', __('Price (coins)'))->min(0)->default(0);
        $form->number('days', __('Days'))->min(0)->default(30)->help(__('0 = forever'));
        $form->number('pin_chats', __('Extra pinned chats'))->min(0)->max(1000)->default(0);
        $form->checkbox('privileges', __('Privileges'))
            ->options(array_map(fn (array $meta): string => $meta[0], Vips::PRIVILEGES));
        $form->switch('enabled', __('On sale'))->default(true);

        $form->saving(function (Form $form): void {
            // An upload left empty arrives as null, and these columns hold an empty string when there is no picture.
            foreach (['image', 'background', 'image_type'] as $column) {
                if ($form->{$column} === null) {
                    $form->{$column} = '';
                }
            }
            foreach (['color_page' => '#111111', 'color_gold' => '#FFD700', 'color_light' => '#FFF3B0'] as $column => $fallback) {
                if (empty($form->{$column})) {
                    $form->{$column} = $fallback;
                }
            }
            $form->price = (int) ($form->price ?? 0);
            $form->days = (int) ($form->days ?? 30);
            $form->pin_chats = (int) ($form->pin_chats ?? 0);

            $raw = $form->privileges;
            if (is_array($raw)) {
                $picked = array_keys(array_filter($raw));
                $form->privileges = json_encode(array_values($picked));
            }
        });

        return $form;
    }
}
