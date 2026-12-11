<?php

namespace Modules\Vip\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Modules\Vip\Models\VipWare;

/** The wares a level hands out: the identity row and the assets grid of each VIP level. */
class VipWareController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'vip-wares';

    public function index(Content $content)
    {
        return $content->title('VIP Wares')->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title('VIP Wares')->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title('VIP Wares')->body($this->form()->edit($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new VipWare());
        $grid->model()->orderBy('level')->orderBy('sort');

        $grid->column('level', 'Level')->sortable();
        $grid->filter(function ($filter): void {
            $filter->equal('level', 'Level');
            $filter->equal('section', 'Section')->select(['identity' => 'Identity', 'assets' => 'Assets']);
        });
        $grid->column('section', 'Section');
        $grid->column('item', 'Item');
        $grid->column('title', 'Title');
        $grid->column('media_url', 'File')->downloadable();
        $grid->column('value', 'Value');
        $grid->column('sort', 'Order')->sortable();

        $grid->disableExport();

        return $grid;
    }

    protected function form()
    {
        $form = new Form(new VipWare());

        $form->number('level', 'Level')->required()->min(1)->max(99);
        $form->select('section', 'Section')->options(['identity' => 'Identity', 'assets' => 'Assets'])->default('identity');
        $form->text('item', 'Item key')->required()->help('frame, title, name, badge, entry_banner, profile_card, chat_bubble, chat_color, entrance, gif_avatar, room_theme');
        $form->text('title', 'Title')->required();
        $form->number('type', 'Ware type')->default(0)->help('Store ware type number; 18 for a name colour');
        $form->file('media_url', 'File (SVGA, VAP, MP4, GIF, PNG or WebP)')->move('vip')->uniqueName();
        $form->text('value', 'Value')->help('A colour, a text, or empty');
        $form->number('sort', 'Order')->default(0);

        return $form;
    }
}
