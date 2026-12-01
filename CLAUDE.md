# Petunjuk untuk Claude (baca ini dulu)

Repo ini dikerjakan oleh 8 Claude. Ron akan berkata: 'Kamu Claude N, cari tugasmu di repo' (N = 1 sampai 8). Ikuti langkah di bawah.

## Langkah

1. Cari N di tabel dan buka file prompt-mu.
2. Baca `docs/prompts/G1-ATURAN.md` (aturan bersama dan kepemilikan folder), lalu prompt-mu.
3. Baca `README.md` (visi dan status), `docs/ARCHITECTURE.md`, `docs/CONVENTIONS.md`, dan `docs/adr/` (keputusan arsitektur dan cara memigrasikan kode prototipe).
4. Kerjakan hanya di folder milikmu.
5. Setelah selesai, tulis `docs/status/G1-A<N>.md` (format di G1-ATURAN.md) dan laporkan ke Ron.

## Tabel Gelombang 1

| Kamu | Peran | Prompt | Mulai di langkah |
|---|---|---|---|
| Claude 1 | Fondasi dan arsitektur | docs/prompts/G1-A1-fondasi.md | 1 (sudah dikerjakan; lihat docs/status/G1-A1.md) |
| Claude 2 | Pipeline data peta | docs/prompts/G1-A2-data-peta.md | 2 |
| Claude 3 | Dunia | docs/prompts/G1-A3-dunia.md | 3 |
| Claude 4 | Kendaraan | docs/prompts/G1-A4-kendaraan.md | 3 |
| Claude 5 | Backend dan server dunia bersama | docs/prompts/G1-A5-backend.md | 2 |
| Claude 6 | Cuaca, waktu, dan bencana | docs/prompts/G1-A6-cuaca.md | 2 |
| Claude 7 | Karakter, NPC, dan lalu lintas | docs/prompts/G1-A7-karakter-npc.md | 4 |
| Claude 8 | UI, aset, dan performa laptop/HP | docs/prompts/G1-A8-ui-aset.md | 4, setelah PR Claude 7 di-merge |

**Urutan:** Ron yang menentukan kapan tiap langkah dimulai.
- Langkah 1: Claude 1 (selesai sebagian; lihat status).
- Langkah 2: Claude 2, 5, 6.
- Langkah 3: Claude 3, 4.
- Langkah 4: Claude 7, lalu Claude 8 setelah PR Claude 7 di-merge (keduanya menyunting `main.gd`).

Jika kamu dijalankan sebelum langkahmu tiba atau sebelum PR langkah sebelumnya di-merge, hentikan dan beri tahu Ron.

## Ringkasan aturan (rinci di docs/prompts/G1-ATURAN.md)

- Sunting hanya folder milikmu, ditambah `docs/status/G1-A<N>.md`. Kode prototipe lama di `godot/scripts/` dimigrasikan bertahap oleh pemiliknya (tabel di `docs/adr/0002-struktur-modul-dan-migrasi.md`).
- Butuh perubahan kontrak: tulis di `docs/CONTRACT_CHANGES.md`, hentikan bagian yang bergantung padanya, beri tahu Ron.
- Kerja di branch `agent/g1-a<N>-nama`, buka PR ke `main`. **Jangan push langsung ke main dan jangan push tanpa persetujuan Ron.**
- Jangan mengomit rahasia. Teks untuk pemain berbahasa Indonesia; identifier berbahasa Inggris.
- Jangan mengarang hasil. Yang belum bisa dijalankan atau diuji harus ditulis jelas sebagai belum teruji.
- Jika kamu tidak punya akses tulis ke repo, siapkan perubahan lokal dan minta Ron memberi akses atau mendorongnya.
- Laporan ke Ron cukup menyebut apa yang berubah, bukan menempel ulang seluruh file.
