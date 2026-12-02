<?php

namespace Modules\Wallet\Tests\Unit;

use PHPUnit\Framework\TestCase;

/** Owner order 12-02: the milestone coin-log type reads «Role Earnings» / «مكتسبات المناصب», never «Milestone» / «وسام». */
class CoinLogMilestoneTypeIsCalledRoleEarningsTest extends TestCase
{
    private function lang(string $code): array
    {
        return json_decode((string) file_get_contents(dirname(__DIR__, 2) . "/Resources/lang/{$code}.json"), true, 512, JSON_THROW_ON_ERROR);
    }

    public function test_english_labels_are_role_earnings(): void
    {
        $en = $this->lang('en');
        $this->assertSame('Role Earnings', $en['coin_log_type_milestone']);
        $this->assertSame('Role Earnings', $en['milestone']);
    }

    public function test_arabic_labels_are_role_earnings(): void
    {
        $ar = $this->lang('ar');
        $this->assertSame('مكتسبات المناصب', $ar['coin_log_type_milestone']);
        $this->assertSame('مكتسبات المناصب', $ar['milestone']);
    }

    public function test_no_wallet_language_file_shows_the_old_words(): void
    {
        foreach (glob(dirname(__DIR__, 2) . '/Resources/lang/*.json') as $file) {
            foreach (['milestone', 'coin_log_type_milestone'] as $key) {
                $value = json_decode((string) file_get_contents($file), true, 512, JSON_THROW_ON_ERROR)[$key] ?? null;
                if ($value === null) {
                    continue;
                }
                $this->assertDoesNotMatchRegularExpression('/milestone|ميلستون|مكافآت المناصب/iu', $value, basename($file) . " {$key}");
            }
        }
    }
}
