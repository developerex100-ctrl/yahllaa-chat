<?php

namespace Modules\Vip\Tests\Feature;

use App\Support\FeatureCalls;
use Modules\Vip\Services\VipService;
use Tests\TestCase;

class VipPrivilegeTest extends TestCase
{
    public function test_no_vip_means_no_privilege(): void
    {
        $this->assertFalse(FeatureCalls::call('vip.privilege_has', false, 999999, 20));
    }

    public function test_switch_privilege_needs_switch_open(): void
    {
        VipService::grant(424242, 3, 30, 'test');
        $this->assertFalse(VipService::privilegeHas(424242, 29));
        VipService::setSwitch(424242, 29, true);
        $this->assertTrue(VipService::privilegeHas(424242, 29));
    }

    public function test_level_without_privilege_is_false(): void
    {
        VipService::grant(424243, 1, 30, 'test');
        $this->assertFalse(VipService::privilegeHas(424243, 17));
        $this->assertTrue(VipService::privilegeHas(424243, 18));
    }
}
