<?php

namespace Modules\Vip\Console;

use Illuminate\Console\Command;
use Modules\Vip\Services\VipService;

class DeleteExpiredVips extends Command
{
    protected $signature = 'vip:delete-expired';
    protected $description = 'Remove VIP levels whose time has run out.';

    public function handle(): int
    {
        $this->info('Removed: ' . VipService::deleteExpired());

        return self::SUCCESS;
    }
}
