<?php

declare(strict_types=1);

namespace Modules\Badges\Admin\Selectables;

use Encore\Admin\Grid\Selectable;
use Modules\Badges\Entities\Badge;

/** The badge picker a reward form opens: one row per badge, by priority (the order the panel lists them in). */
class Badges extends Selectable
{
    public $model = Badge::class;

    public static function name(): string
    {
        return static::class;
    }

    public function make(): void
    {
        $this->model()->orderByDesc('priority')->orderBy('id');

        $this->column('id', __('ID'));
        $this->column('name', __('Name'));
        $this->column('priority', __('Priority'));
        $this->column('default_days', __('Days'))->display(fn ($days) => (int) $days === 0 ? __('forever') : (int) $days);
    }
}
