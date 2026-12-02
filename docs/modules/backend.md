# Modul Backend dan Server Dunia Bersama (G1-A5)

Status: **sebagian**. Skema database dan ujinya sudah ditulis, tetapi **belum dijalankan**. Server dunia dan klien jaringan belum dibuat.

## Tujuan
Landasan satu dunia bersama: akun, sesi, data pemain, dan uang yang tidak bisa dicurangi klien.

## Rancangan server dunia (sesuai ADR 0001)
- **Server otoritatif**: build Godot headless dari proyek yang sama. Klien hanya mengirim niat (mis. 'gerak ke arah X'), server yang menentukan keadaan.
- **Transport**: WebSocket (`WebSocketMultiplayerPeer` di `MultiplayerAPI` Godot). Jalan di browser, Android, dan desktop. Di halaman https klien harus memakai `wss://`, jadi server berada di belakang reverse proxy ber-TLS.
- **Wilayah**: dunia dibagi per chunk (usulan 500 m, ditetapkan G1-A2). Pemain hanya menerima pembaruan dari chunk di sekitarnya (usulan awal: kotak 3x3 chunk). Satu proses server melayani sekelompok chunk.
- **Siapa berwenang atas apa**: posisi, uang, kepemilikan, dan waktu dunia dimiliki server. Klien tidak pernah menulis langsung ke database.
- **Penyimpanan**: Postgres (Supabase). Server memakai kunci `service_role`; klien hanya boleh membaca miliknya lewat RLS.

## Akun dan sesi
1. Klien masuk lewat Supabase Auth (email + kata sandi) memakai addon pada `THIRD_PARTY.md`, lalu mendapat token (JWT).
2. Klien membuka WebSocket dan mengirim token sebagai pesan pertama.
3. Server memverifikasi token dengan memanggil endpoint pengguna Supabase Auth, lalu membuat sesi. Belum diuji.
4. Pemulihan kata sandi memakai fitur email reset bawaan Supabase Auth.
- **Karakter per akun: 3.** Alasan: cukup untuk beberapa peran, tetapi membatasi pembuatan akun ganda untuk menggandakan uang. Ditegakkan trigger database. Bisa ditinjau ulang.

## Data dan uang
- Tabel: `profiles`, `characters`, `wallets`, `ledger_entries` (`supabase/migrations/20261202000000_accounts_ledger.sql`).
- **Semua perubahan uang lewat `ledger_post` / `ledger_transfer`**: idempoten (kunci per karakter), saldo tidak boleh negatif, ledger hanya bisa ditambah (update, delete, truncate ditolak trigger). Fungsi hanya bisa dipanggil `service_role`.
- `ledger_verify()` mengembalikan dompet yang saldonya tidak cocok dengan jumlah ledger; harus kosong.
- Ledger tidak punya foreign key ke karakter, supaya penghapusan akun tidak terblokir. Sisa barisnya hanya uuid yatim, jumlah, dan alasan.
- **Skema properti (persil, bangunan, kepemilikan, riwayat): belum dibuat.** Menunggu ID tempat dari paket data G1-A2.

## Data pribadi yang disimpan (dan alasannya)
| Data | Alasan |
|---|---|
| Email (di Supabase Auth) | Masuk dan pemulihan |
| Nama tampilan, nama karakter | Tampil di dunia |
| Posisi terakhir: chunk + meter lokal, **satu baris yang ditimpa** | Melanjutkan permainan; tanpa riwayat lokasi |
| Saldo dan ledger | Ekonomi |

Tidak ada pelacakan lokasi di luar kebutuhan game. Penghapusan akun menghapus profil, karakter, dan dompet.

## Keamanan
- RLS aktif di semua tabel; klien hanya `select` miliknya sendiri.
- Rahasia hanya di `server/.env` (contoh: `server/.env.example`).
- Batas laju: rencana token bucket per koneksi di server (belum dibuat).

## Cara menjalankan uji
```
supabase start
supabase test db
```
**Belum pernah dijalankan.** Sesi Claude tidak punya Postgres atau Supabase CLI. Bagian yang paling mungkin perlu perbaikan: `insert into auth.users (id)` di berkas uji (kolom wajib bisa berbeda antarversi Supabase) dan kode error yang diharapkan.

## Belum dikerjakan
Server dunia headless, klien di `godot/modules/network/`, protokol pesan, batas laju, skema properti, pemasukan addon Supabase.

## Kebutuhan aset
Tidak ada.

## Keterbatasan
Semua yang tertulis di sini belum dijalankan; lihat bagian uji.
