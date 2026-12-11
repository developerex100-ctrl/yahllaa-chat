<?php

namespace Modules\Vip\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Modules\Vip\Models\VipLevel;

/** VIP 1 to 7: the price, the days, the colours and the files each level wears. */
class VipLevelController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'vip-levels';

    protected $title = 'VIP Levels';

    public function index(Content $content)
    {
        return $content->title('VIP Levels')->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title('VIP Levels')->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title('VIP Levels')->body($this->form()->edit($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new VipLevel());
        $grid->model()->orderBy('level');

        $grid->column('level', 'Level')->sortable();
        $grid->column('name', 'Name');
        $grid->column('price_coins', 'Price (coins)')->display(fn ($v) => number_format((int) $v));
        $grid->column('days', 'Days');
        $grid->column('color', 'Colour')->display(fn ($c) => "<span style='color:$c'>&#9632; $c</span>");
        $grid->column('badge_url', 'Badge')->downloadable();
        $grid->column('can_buy', 'Buy')->switch();
        $grid->column('can_gift', 'Gift')->switch();
        $grid->column('is_open', 'Open')->switch();

        $grid->disableExport();

        return $grid;
    }

    protected function form()
    {
        $form = new Form(new VipLevel());

        $form->number('level', 'Level')->required()->min(1)->max(99)->help('One row per level: VIP 1 to VIP 7');
        $form->text('name', 'Name')->required();
        $form->number('price_coins', 'Price (coins)')->min(0)->default(0);
        $form->number('days', 'Days')->min(0)->default(30);
        $form->number('award_exp', 'Experience awarded')->min(0)->default(0);
        $form->color('color', 'Colour')->default('#E8C26A');
        $form->file('badge_url', 'Badge (next to the name)')->move('vip')->uniqueName()->help('SVGA, VAP, MP4, GIF, PNG or WebP');
        // $form->file('frame_url', 'Avatar frame')->move('vip')->uniqueName()->help('SVGA, VAP, MP4, GIF, PNG or WebP');
        // $form->file('bubble_url', 'Chat bubble')->move('vip')->uniqueName()->help('SVGA, VAP, MP4, GIF, PNG or WebP');
        // $form->file('entrance_url', 'Entrance animation')->move('vip')->uniqueName()->help('SVGA, VAP, MP4, GIF, PNG or WebP');
        // $form->file('card_url', 'Profile card')->move('vip')->uniqueName()->help('SVGA, VAP, MP4, GIF, PNG or WebP');
        $form->html('<p style="margin:8px 0;color:#8a6d2f">Assets (frame, bubble, entrance, entry banner, profile card, name colour) are uploaded in the Store with the VIP option on, and linked here in VIP Wares. This page keeps only the badge next to the name.</p>');
        $form->switch('can_buy', 'Can be bought')->default(1);
        $form->switch('can_gift', 'Can be gifted')->default(1);
        $form->switch('is_open', 'On sale')->default(1);

        return $form;
    }
}
