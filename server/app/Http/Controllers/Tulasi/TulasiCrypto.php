<?php

namespace App\Http\Controllers\Tulasi;

/**
 * Pertukaran pesan dengan platform Tulasi (grlive.in).
 *
 * Panduan merchant: merchant memegang Kunci Pribadi (Pedagang) untuk MEMBUKA
 * pesan yang dikirim platform, dan memakai Kunci Publik (Platform) untuk
 * MENGUNCI balasan. Kedua kunci ditaruh sebagai berkas PEM di
 * storage/app/tulasi/, tidak pernah di dalam kode atau database.
 */
final class TulasiCrypto
{
    /** Membuka payload masuk menjadi array. Null bila tidak bisa dibuka. */
    public static function open(string $body): ?array
    {
        $body = trim($body);
        if ($body === '') {
            return null;
        }

        // Sebagian dokumen mengirim JSON biasa saat uji, jadi itu diterima apa adanya.
        $plain = json_decode($body, true);
        if (is_array($plain)) {
            return $plain;
        }

        $data = json_decode($body, true);
        $cipher = $body;
        if (is_array($data)) {
            $cipher = (string) ($data['data'] ?? $data['payload'] ?? $data['content'] ?? '');
        }
        $cipher = trim($cipher, " \t\n\r\0\x0B\"");

        $raw = base64_decode($cipher, true);
        if ($raw === false || $raw === '') {
            return null;
        }

        $key = self::privateKey();
        if ($key === null) {
            return null;
        }

        foreach ([OPENSSL_PKCS1_PADDING, OPENSSL_PKCS1_OAEP_PADDING, OPENSSL_NO_PADDING] as $padding) {
            $out = '';
            if (@openssl_private_decrypt($raw, $out, $key, $padding) && $out !== '') {
                $json = json_decode($out, true);
                if (is_array($json)) {
                    return $json;
                }
            }
        }

        return null;
    }

    /** Mengunci balasan dengan kunci publik platform. Null bila kunci belum ada. */
    public static function seal(array $data): ?string
    {
        $key = self::publicKey();
        if ($key === null) {
            return null;
        }

        $out = '';
        if (! @openssl_public_encrypt(json_encode($data), $out, $key, OPENSSL_PKCS1_PADDING)) {
            return null;
        }

        return base64_encode($out);
    }

    private static function privateKey()
    {
        return self::load(config('tulasi.private_key_path'));
    }

    private static function publicKey()
    {
        return self::load(config('tulasi.public_key_path'));
    }

    private static function load(?string $path)
    {
        if ($path === null || ! is_file($path)) {
            return null;
        }

        $pem = (string) file_get_contents($path);
        if (trim($pem) === '') {
            return null;
        }

        // Kunci yang ditempel tanpa baris header PEM dibungkus di sini.
        if (! str_contains($pem, '-----BEGIN')) {
            $body = chunk_split(preg_replace('/\s+/', '', $pem), 64, "\n");
            $type = str_contains($path, 'public') ? 'PUBLIC KEY' : 'PRIVATE KEY';
            $pem = "-----BEGIN {$type}-----\n{$body}-----END {$type}-----\n";
        }

        return openssl_pkey_get_private($pem) ?: openssl_pkey_get_public($pem) ?: null;
    }
}
