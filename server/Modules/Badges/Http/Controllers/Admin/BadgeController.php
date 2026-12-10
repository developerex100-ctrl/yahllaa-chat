<?php

declare(strict_types=1);

namespace Modules\Badges\Http\Controllers\Admin;

use App\Admin\Controllers\MainController;
use Encore\Admin\Controllers\HasResourceActions;
use Encore\Admin\Form;
use Encore\Admin\Grid;
use Encore\Admin\Layout\Content;
use Encore\Admin\Show;
use Modules\Badges\Entities\Badge;

/** The badges screen: the name, the priority and the picture of every badge. */
class BadgeController extends MainController
{
    use HasResourceActions;

    public $permission_name = 'badges';

    public function index(Content $content)
    {
        return $content->title(__('badges::feature.name'))->body($this->grid());
    }

    public function create(Content $content)
    {
        return parent::create($content->title(__('badges::feature.name'))->body($this->form()));
    }

    public function edit($id, Content $content)
    {
        return parent::edit($id, $content->title(__('badges::feature.name'))->body($this->form()->edit($id)));
    }

    public function show($id, Content $content)
    {
        return parent::show($id, $content->title(__('badges::feature.name'))->body($this->detail($id)));
    }

    protected function grid()
    {
        $grid = new Grid(new Badge());

        $grid->id(__('ID'));
        $grid->column('image', __('Picture'))->image('', 60);
        $grid->column('name', __('Name'));
        $grid->column('priority', __('Priority'))->sortable();
        $grid->column('holders_count', __('Holders'));
        $grid->column('created_at', __('Created at'));

        $grid->model()->withCount('holders')->orderByDesc('priority')->orderBy('name');
        $grid->disableExport();
        $this->extendGrid($grid);

        return $grid;
    }

    protected function detail($id)
    {
        $show = new Show(Badge::query()->findOrFail($id));

        $show->field('id', __('ID'));
        $show->field('image', __('Picture'))->image('', 200);
        $show->field('name', __('Name'));
        $show->field('priority', __('Priority'));
        $show->field('image_type', __('File type'));
        $show->field('created_at', __('Created at'));

        return $show;
    }

    protected function form()
    {
        $form = new Form(new Badge());

        $form->text('name', __('Name'))->required()->rules('required|max:100|unique:badges,name,{{id}}');
        $form->number('priority', __('Priority'))->default(0)->min(0)->help(__('The higher number is listed first.'));
        $form->image('image', __('Picture'))->required()->uniqueName()->help(__('PNG, JPG, GIF or WebP.'));
        $form->select('image_type', __('File type'))->options([
            'image' => __('Picture'),
            'webp' => __('Animated WebP'),
            'svga' => 'SVGA',
            'vap' => 'VAP',
            'alpha' => __('Alpha video'),
        ])->default('image');

        $form->tools(function (Form\Tools $tools): void {
            $tools->disableDelete();
            $tools->disableView();
        });

        return $form;
    }
}
