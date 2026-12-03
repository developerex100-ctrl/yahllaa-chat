<?php

namespace Modules\GamesUtd\Tests\Feature;

use App\Admin\Support\PanelSlots;
use Tests\TestCase;

/** The Third Party settings card of the games is this add-on's piece of the base screen (PanelSlots); moved from Games' GamesPanelSlotsTest (2026-11-23). */
final class GamesUtdPanelSlotsTest extends TestCase
{
    use \Illuminate\Foundation\Testing\DatabaseTransactions;

    public function test_the_add_on_registers_its_third_party_settings_card(): void
    {
        $this->assertSame('games_utd::admin.settings.game', PanelSlots::get('settings.third_party', 'games')['view']);
    }
}
