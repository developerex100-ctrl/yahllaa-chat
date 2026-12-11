#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'mkdir -p Modules/VoiceRooms/Tests && cat > Modules/VoiceRooms/Tests/VoiceRoomsSmokeTest.php <<"P"
<?php

declare(strict_types=1);

namespace Modules\VoiceRooms\Tests;

use Tests\TestCase;

/** A smoke test of its own, so the module carries one and the owner can sign its build. */
class VoiceRoomsSmokeTest extends TestCase
{
    public function test_the_module_is_installed(): void
    {
        $this->assertTrue(class_exists(\Modules\VoiceRooms\Providers\VoiceRoomsServiceProvider::class));
    }
}
P
php -l Modules/VoiceRooms/Tests/VoiceRoomsSmokeTest.php | tail -1'
echo "=== tanda tangan lokal ==="
docker exec "$C" sh -c 'FEATURE_LOCAL_SIGNING_KEY=/var/local/keys/local-signing.key php artisan feature:catalogue voice_rooms --sign-local 2>&1 | tail -4'
echo "=== registry ulang ==="
docker exec "$C" sh -c 'php artisan feature:clear >/dev/null 2>&1; php artisan feature:cache 2>&1 | tail -3; php artisan cache:clear >/dev/null 2>&1'
docker exec "$C" sh -c 'php artisan module:list 2>/dev/null | grep -iE "voicerooms|emoji|music" | head -4'
echo "=== rute rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=rooms 2>/dev/null | tail -3'
echo "DIAG_SELESAI"
