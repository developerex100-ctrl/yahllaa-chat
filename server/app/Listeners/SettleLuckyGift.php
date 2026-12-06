<?php

declare(strict_types=1);

namespace App\Listeners;

use App\Lucky\LuckyGift;
use Modules\Gifts\Events\GiftSent;

/**
 * A gift has committed: if the owner marked it lucky, roll and pay the sender. Wrapped in the
 * service, so a failure here can never turn a paid gift into an error for the sender.
 */
final class SettleLuckyGift
{
    public function handle(GiftSent $event): void
    {
        LuckyGift::settle($event);
    }
}
