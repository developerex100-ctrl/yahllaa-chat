<?php

namespace Modules\Vip\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Modules\Vip\Models\VipPrivilege;

/** Which privilege each level carries, and whether the user may switch it on and off. */
class VipPrivilegeController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'vip-privileges';

    public function index(Content $content)
    {
        return $content->title('VIP Privileges')->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title('VIP Privileges')->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title('VIP Privileges')->body($this->form()->edit($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new VipPrivilege());
        $grid->model()->orderBy('level')->orderBy('kind');

        $grid->column('level', 'Level')->sortable();
        $grid->column('kind', 'Kind');
        $grid->column('name', 'Name');
        $grid->column('mode', 'Mode');
        $grid->column('user_switch', 'User switch')->switch();

        $grid->filter(function ($filter): void {
            $filter->equal('level', 'Level');
        });
        $grid->disableExport();

        return $grid;
    }

    protected function form()
    {
        $form = new Form(new VipPrivilege());

        $form->number('level', 'Level')->required()->min(1)->max(99);
        $form->number('kind', 'Kind')->required()->help('18 name colour, 20 hide last seen, 29 hide read receipts, 13 hide visits');
        $form->text('name', 'Name')->required();
        $form->image('icon_url', 'Icon')->move('vip')->uniqueName();
        $form->select('mode', 'Mode')->options(['static' => 'Always on', 'switch' => 'User may switch'])->default('static');
        $form->switch('user_switch', 'User may switch it')->default(0);

        return $form;
    }
}
