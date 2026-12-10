# Badges (module vendor sendiri)

Lencana = nama + prioritas + gambar/animasi. Tidak ada jenis dan tidak ada level.
Diberikan manual dari panel, atau sebagai hadiah oleh fitur lain.

## Yang disediakan untuk fitur lain

`Modules\Badges\Support\Badges`:

- `Badges::award(int $userId, int $badgeId, ?int $days = null, string $source = 'feature'): bool`
  Memberi lencana; kalau user sudah punya, yang berlaku diperpanjang (bukan dobel). `$days = null` berarti selamanya.
- `Badges::revoke(int $userId, int $badgeId): bool`
- `Badges::held(array $userIds): array` — lencana yang ditampilkan tiap user, urut sesuai pilihan user, untuk baris nama di profil/room.
- `Badges::ofUser(int $userId): array` — lencana satu user beserta sisa waktunya.

Lewat `FeatureCalls` (aman kalau fitur dimatikan, pemanggil dapat `false`/array kosong):

- `badges.award` — `(int $userId, int $badgeId, ?int $days, string $source): bool`
- `badges.held` — `(array $userIds): array`

## API aplikasi

- `GET /api/v2/badges` → `{code:1, data:{all:[{id,name,image,image_type,priority,held}], mine:[...]}}`
- `POST /api/v2/badges/wear` `{order:[id,...], hidden:[id,...]}` → urutan dan tampil/sembunyi milik user (maksimal 8).

## Panel

- `admin/badges` — daftar, tambah, ubah, hapus lencana (nama unik, prioritas, gambar, tipe file).
- `admin/badge-users` — beri lencana dengan ID user + jumlah hari (0 = selamanya) dan riwayat semua lencana yang diberikan.

## Pemasangan di server

1. Deploy folder `Modules/Badges`.
2. Tambahkan `"Badges": true` di `modules_statuses.json`.
3. `php artisan migrate` (tabel `badges`, `badge_users`).
4. `php artisan optimize:clear`.
