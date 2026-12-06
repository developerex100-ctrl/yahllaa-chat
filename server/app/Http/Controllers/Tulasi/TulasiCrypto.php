<?php

namespace App\Http\Controllers\Tulasi;

/**
 * Pertukaran pesan dengan platform Tulasi, persis seperti Encryption Helper di
 * panduan merchant mereka: RSA/ECB/PKCS1Padding, plaintext dipecah per 200 byte,
 * tiap potongan di-Base64, lalu digabung dengan tanda titik dua. Payload besar
 * tidak muat dalam satu blok RSA, karena itu dipecah.
 */
final class TulasiCrypto
{
    private const CHUNK = 200;

    private const SEP = ':';

    /** Membuka badan permintaan menjadi array. Null bila tidak bisa dibuka. */
    public static function open(string $body): ?array
    {
        $body = trim($body, " \t\n\r\0\x0B\"");
        if ($body === '') {
            return null;
        }

        // Tester di panel kadang mengirim JSON biasa; itu diterima apa adanya.
        if ($body[0] === '{' || $body[0] === '[') {
            $json = json_decode($body, true);

            return is_array($json) ? $json : null;
        }

        $key = self::load(config('tulasi.private_key_path'), 'private');
        if ($key === null) {
            return null;
        }

        $plain = '';
        foreach (explode(self::SEP, $body) as $chunk) {
            $chunk = trim($chunk);
            if ($chunk === '') {
                continue;
            }

            $raw = base64_decode($chunk, true);
            if ($raw === false) {
                return null;
            }

            $piece = '';
            if (! @openssl_private_decrypt($raw, $piece, $key, OPENSSL_PKCS1_PADDING)) {
                return null;
            }
            $plain .= $piece;
        }

        $json = json_decode($plain, true);

        return is_array($json) ? $json : null;
    }

    /** Mengunci balasan dengan kunci publik platform. */
    public static function seal(array $data): ?string
    {
        $key = self::load(config('tulasi.public_key_path'), 'public');
        if ($key === null) {
            return null;
        }

        $json = (string) json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $chunks = [];
        foreach (str_split($json, self::CHUNK) as $piece) {
            $cipher = '';
            if (! @openssl_public_encrypt($piece, $cipher, $key, OPENSSL_PKCS1_PADDING)) {
                return null;
            }
            $chunks[] = base64_encode($cipher);
        }

        return implode(self::SEP, $chunks);
    }

    private static function load(?string $path, string $kind)
    {
        if ($path === null || ! is_file($path)) {
            return null;
        }

        $pem = (string) file_get_contents($path);
        if (trim($pem) === '') {
            return null;
        }

        if (! str_contains($pem, '-----BEGIN')) {
            $type = $kind === 'public' ? 'PUBLIC KEY' : 'PRIVATE KEY';
            $body = chunk_split(preg_replace('/\s+/', '', $pem), 64, "\n");
            $pem = "-----BEGIN {$type}-----\n{$body}-----END {$type}-----\n";
        }

        return $kind === 'public'
            ? openssl_pkey_get_public($pem)
            : openssl_pkey_get_private($pem);
    }
}
