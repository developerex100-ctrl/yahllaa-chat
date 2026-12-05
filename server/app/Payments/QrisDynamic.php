<?php

declare(strict_types=1);

namespace App\Payments;

/**
 * Turns the owner's static QRIS into a QRIS that carries this order's amount.
 *
 * A static QRIS is plain EMVCo text: tag 01 says 11 (one code, any amount) and there is no tag 54.
 * Writing tag 54 into it and flipping tag 01 to 12 is exactly what a merchant's "atur harga" screen
 * does, and the CRC in tag 63 must then be recomputed or every reader refuses the code. The merchant
 * block (tags 26 to 51, the NMID) is copied untouched, so the money still lands on the same merchant.
 *
 * Anything unexpected returns the payload unchanged: a code without an amount still works, a code
 * with a wrong length or a stale CRC does not.
 */
final class QrisDynamic
{
    public static function withAmount(string $payload, int $amount): string
    {
        if ($amount <= 0) {
            return $payload;
        }

        $fields = self::parse($payload);

        if ($fields === null) {
            return $payload;
        }

        unset($fields['63']);
        $fields['01'] = '12';
        $fields['54'] = (string) $amount;

        ksort($fields, SORT_STRING);

        $body = '';

        foreach ($fields as $id => $value) {
            $body .= $id . str_pad((string) strlen($value), 2, '0', STR_PAD_LEFT) . $value;
        }

        $body .= '6304';

        return $body . self::crc16($body);
    }

    /** @return array<string,string>|null */
    private static function parse(string $payload): ?array
    {
        $fields = [];
        $i = 0;
        $length = strlen($payload);

        while ($i + 4 <= $length) {
            $id = substr($payload, $i, 2);
            $size = substr($payload, $i + 2, 2);

            if (! ctype_digit($id) || ! ctype_digit($size)) {
                return null;
            }

            $size = (int) $size;
            $value = substr($payload, $i + 4, $size);

            if (strlen($value) !== $size) {
                return null;
            }

            $fields[$id] = $value;
            $i += 4 + $size;

            if ($id === '63') {
                break;
            }
        }

        return isset($fields['00']) ? $fields : null;
    }

    private static function crc16(string $data): string
    {
        $crc = 0xFFFF;
        $length = strlen($data);

        for ($i = 0; $i < $length; $i++) {
            $crc ^= ord($data[$i]) << 8;

            for ($bit = 0; $bit < 8; $bit++) {
                $crc = ($crc & 0x8000) ? (($crc << 1) ^ 0x1021) : ($crc << 1);
                $crc &= 0xFFFF;
            }
        }

        return strtoupper(str_pad(dechex($crc), 4, '0', STR_PAD_LEFT));
    }
}
