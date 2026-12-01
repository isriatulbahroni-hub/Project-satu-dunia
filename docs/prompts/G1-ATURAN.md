# Aturan Bersama Gelombang 1

Berlaku untuk G1-A1 sampai G1-A8. Dimiliki Arsitek (G1-A1).

## Visi
Dunia bersama (multiplayer) yang dikejar sedekat mungkin dengan dunia nyata, mulai dari Indonesia, diperluas bertahap. Sasaran: laptop/PC dan HP. Pemain bisa berkendara, membeli tanah dan rumah, bertani, bekerja, menjabat, membuat paspor dan pergi ke negara lain. Cuaca dan bencana mengikuti Indonesia. Baca README.md untuk rincian dan batas privasi.

## Teknologi
- Engine: **Godot 4.7.2**, bahasa **GDScript** (alasan dan alternatif: `docs/adr/0001-engine-dan-arsitektur.md`).
- Renderer proyek saat ini: GL Compatibility. Jangan mengubahnya tanpa ADR.
- Pipeline data: Python (`tools/`).
- Server dunia bersama: build Godot headless dengan WebSocket, ditambah Postgres/Supabase (ADR 0001, dikerjakan G1-A5).
- Area pilot: Sarinah–Thamrin, Jakarta Pusat (sudah ada datanya), lalu diperluas.

## Keterbatasan yang harus dinyatakan jujur
- Sesi Claude umumnya **tidak bisa menjalankan Godot**. Tulis GDScript dan file `.tscn` dengan teliti, tetapi tandai di laporan bahwa itu **belum dijalankan** bila memang belum.
- Claude **tidak membuat aset 3D, tekstur, atau suara**. Yang dibuat: kode, data, skrip, konfigurasi, dokumen. Kebutuhan aset ditulis sebagai daftar di dokumen modulmu (nama, fungsi, perkiraan kerumitan).
- Bagian yang bisa diuji tanpa tampilan (logika murni, skrip Python, skema DB) wajib punya uji otomatis.
- Jangan mengklaim sesuatu 'jalan' tanpa menjalankannya.

## Struktur dan kepemilikan folder
Hanya boleh menyunting folder milik sendiri. Folder milik orang lain hanya dibaca.

| Agen | Nama | Memiliki |
|---|---|---|
| G1-A1 | Fondasi | root (`.github/`, `.gitattributes`, `.gitignore`), `godot/project.godot`, `godot/scenes/main.tscn`, `godot/scripts/main.gd` (lihat aturan migrasi), `godot/core/**`, kerangka uji `godot/tests/run_tests.*`, `docs/**` kecuali yang dimiliki agen lain |
| G1-A2 | Data peta | `tools/**` (kecuali `tools/asset-pipeline/`), `godot/data/**`, `docs/modules/data-pipeline.md` |
| G1-A3 | Dunia | `godot/modules/world/**`, `godot/scripts/osm_city.gd` (untuk dipindahkan), `docs/modules/world.md` |
| G1-A4 | Kendaraan | `godot/modules/vehicles/**`, `docs/modules/vehicle.md` |
| G1-A5 | Backend | `server/**`, `supabase/**`, `godot/modules/network/**`, `docs/modules/backend.md` |
| G1-A6 | Cuaca, waktu, bencana | `godot/modules/weather/**`, `docs/modules/weather.md` |
| G1-A7 | Karakter, NPC, lalu lintas | `godot/modules/characters/**`, `docs/modules/characters.md` |
| G1-A8 | UI, aset, performa | `godot/modules/ui/**`, `godot/scripts/osm_minimap*.gd` (untuk dipindahkan), `tools/asset-pipeline/**`, `docs/modules/ui-assets.md` |

Uji milik modul disimpan di `godot/tests/<modul>/`.

### Aturan migrasi kode prototipe
Pemecahan kode prototipe dilakukan **bertahap oleh pemilik modul**, bukan sekaligus oleh G1-A1 (alasan: ADR 0002). Rangkuman:
- G1-A6 (langkah 2) memindahkan bagian cuaca/matahari/bulan/hujan/langit dari `main.gd`.
- G1-A3 (langkah 3) memindahkan `osm_city.gd` dan menghapus unduhan Overpass di klien.
- G1-A7 (langkah 4) memindahkan pemain, kamera, dan gerak dari `main.gd`.
- G1-A8 (langkah 4, setelah PR G1-A7 di-merge) memindahkan HUD, kontrol sentuh, notifikasi, dan `osm_minimap*.gd`.
- Pada satu waktu **hanya satu agen** menyunting `main.gd`.
- Gunakan `git mv`, jangan mengetik ulang file. Perilaku tidak boleh berubah dalam PR pemindahan. Perbarui uji yang terdampak dalam PR yang sama.

### Aturan modul Godot
- Satu modul = satu folder `godot/modules/<nama>/` berisi skrip, scene, dan sumber daya milik modul itu saja.
- Modul dimuat lewat `core/module_registry.gd`: aktifkan barisnya sendiri (hapus tanda `#`). Antar modul berkomunikasi lewat antarmuka tertulis dan `EventBus` di `godot/core/`. Jangan memanggil internal modul lain.
- Dua agen tidak menyunting file yang sama. File `.tscn` dan `.tres` dianggap milik modulnya; jangan membuat scene bersama.

## Kontrak antar modul
- Antarmuka antar modul ditulis di `docs/ARCHITECTURE.md` dan dokumen modul masing-masing.
- Butuh perubahan kontrak atau butuh sesuatu dari agen lain: tulis usulan di `docs/CONTRACT_CHANGES.md` (tambah di bawah, jangan menghapus entri lain), kerjakan bagian yang tidak bergantung padanya, dan beri tahu Ron.

## Git
- Branch: `agent/g1-a<N>-nama` (contoh `agent/g1-a3-dunia`).
- Satu PR per agen ke `main` (boleh lebih dari satu bila perlu). **Jangan push langsung ke main. Jangan push tanpa persetujuan Ron.**
- Jangan mengomit rahasia (hanya `.env.example`). Jangan menambah file biner besar tanpa persetujuan Ron.
- Teks untuk pemain berbahasa Indonesia; identifier berbahasa Inggris.

## Privasi dan data
- Jangan memasukkan data pribadi warga (nama pemilik rumah, penghuni) ke data game atau uji.
- Jangan menulis kode pelacakan orang atau kendaraan pribadi.
- Hormati lisensi dan syarat penggunaan sumber data (OSM ODbL, Open-Meteo, BMKG). Jangan mengasumsikan; periksa dan catat.

## Definisi selesai
- Uji otomatis untuk bagian yang bisa diuji lulus (jalankan `godot/tests/run_tests.*` bila bisa).
- Dokumen modul memuat: tujuan, cara menjalankan, antarmuka publik, daftar kebutuhan aset, keterbatasan.
- Prototipe tetap bisa dijalankan setelah perubahanmu (atau dinyatakan jelas bila belum diverifikasi).
- Tidak ada perubahan di luar folder milikmu (`git diff --stat`).
- Laporan jujur menyebut apa yang belum dijalankan atau diuji.

## Format laporan (`docs/status/G1-A<N>.md`)
```
LAPORAN G1-A<N> <nama>
Status: selesai | sebagian | terblokir
Yang dibuat: (ringkas)
Cara menjalankan: (perintah)
Hasil uji: (lulus/gagal; yang belum dijalankan ditulis jelas)
Kebutuhan aset: (ringkas, rujuk dokumen modul)
Keterbatasan: (jujur)
Permintaan perubahan kontrak: (ada/tidak, rujuk CONTRACT_CHANGES.md)
Saran untuk gelombang 2:
```
