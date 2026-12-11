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

    /**
     * One row per level and item: the seed already made them, so saving a frame for VIP 1 updates that row
     * instead of inserting a second one (the table refuses a duplicate level + item).
     */
    public function store()
    {
        $level = (int) request('level');
        $item = trim((string) request('item'));
        $existing = $level > 0 && $item !== ''
            ? VipWare::query()->where('level', $level)->where('item', $item)->first()
            : null;

        return $existing ? $this->form()->update($existing->id) : $this->form()->store();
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
        $form->select('item', 'Item')->options([
            'frame' => 'Identity: Frame', 'title' => 'Identity: Title', 'name' => 'Identity: Name', 'badge' => 'Identity: Badge',
            'entry_banner' => 'Identity: Entry Banner', 'profile_card' => 'Identity: Profile Card',
            'chat_bubble' => 'Identity: Chat Bubble', 'chat_color' => 'Identity: Chat Color',
            'entrance' => 'Assets: Entrance', 'gif_avatar' => 'Assets: GIF Avatar', 'room_theme' => 'Assets: Room Theme',
        ])->required();
        $form->text('title', 'Title')->help('Boleh kosong: diisi dari nama item.');
        $form->number('type', 'Ware type')->default(0)->help('Biarkan 0. Hanya 18 yang dipakai (warna nama); jenis lain ditentukan oleh Item.');
        $form->file('media_url', 'File (SVGA, VAP, MP4, GIF, PNG or WebP)')->move('vip')->uniqueName();
        $form->text('value', 'Value')->help('A colour, a text, or empty');
        $form->number('sort', 'Order')->default(0);

        $form->saving(function (Form $form): void {
            $item = (string) $form->item;
            if (trim((string) $form->title) === '') {
                $form->title = ucwords(str_replace('_', ' ', $item));
            }
            $form->section = in_array($item, ['entrance', 'gif_avatar', 'room_theme'], true) ? 'assets' : 'identity';
            if ($item === 'chat_color') {
                $form->type = 18;
            }
        });

        return $form;
    }
}
