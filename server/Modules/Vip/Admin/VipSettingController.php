<?php

namespace Modules\Vip\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Modules\Vip\Models\VipSetting;

/** The VIP settings of the whole feature, one key per row. */
class VipSettingController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'vip-settings';

    public function index(Content $content)
    {
        return $content->title('VIP Settings')->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title('VIP Settings')->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title('VIP Settings')->body($this->form()->edit($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new VipSetting());
        $grid->column('key', 'Key');
        $grid->column('value', 'Value')->limit(60);
        $grid->disableExport();

        return $grid;
    }

    protected function form()
    {
        $form = new Form(new VipSetting());
        $form->text('key', 'Key')->required()->help('For example: gift_enabled, max_days, vip_exp_ratio');
        $form->textarea('value', 'Value');

        return $form;
    }
}
