# Aturan Bersama Gelombang 1

Berlaku untuk G1-A1 sampai G1-A8. Dimiliki Arsitek.

## Visi
Dunia bersama (multiplayer) yang dikejar sedekat mungkin dengan dunia nyata, mulai dari Indonesia, diperluas bertahap. Sasaran: laptop/PC dan HP. Pemain bisa berkendara, membeli tanah dan rumah, bertani, bekerja, menjabat, membuat paspor dan pergi ke negara lain. Cuaca dan bencana mengikuti Indonesia. Baca README.md untuk rincian dan batas privasi.

## Teknologi
- Engine: **Godot 4.7.2**, bahasa **GDScript**. Bahasa lain (C#, GDExtension) hanya bila ADR G1-A1 memutuskannya.
- Renderer proyek saat ini: GL Compatibility (cocok untuk web dan HP). Jangan mengubahnya tanpa ADR.
- Pipeline data: Python (`tools/`).
- Server dunia bersama dan database: ditetapkan G1-A1 (ADR) dan dikerjakan G1-A5. Usulan awal: server otoritatif berupa build Godot headless dari proyek yang sama, ditambah Postgres/Supabase untuk data permanen.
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
| G1-A1 | Fondasi | root (`.github/`, `.gitattributes`, `.gitignore`), `godot/project.godot`, `godot/scenes/main.tscn`, `godot/scripts/main.gd` (menjadi pemuat tipis), `godot/core/**`, kerangka uji `godot/tests/run_all.gd`, `docs/**` kecuali yang dimiliki agen lain |
| G1-A2 | Data peta | `tools/**`, `godot/data/**`, `docs/modules/data-pipeline.md` |
| G1-A3 | Dunia | `godot/modules/world/**`, `docs/modules/world.md` |
| G1-A4 | Kendaraan | `godot/modules/vehicles/**`, `docs/modules/vehicle.md` |
| G1-A5 | Backend | `server/**`, `supabase/**`, `godot/modules/network/**`, `docs/modules/backend.md` |
| G1-A6 | Cuaca, waktu, bencana | `godot/modules/weather/**`, `docs/modules/weather.md` |
| G1-A7 | Karakter, NPC, lalu lintas | `godot/modules/characters/**`, `docs/modules/characters.md` |
| G1-A8 | UI, aset, performa | `godot/modules/ui/**`, `tools/asset-pipeline/**`, `docs/modules/ui-assets.md` |

Uji milik modul disimpan di `godot/tests/<modul>/`. Pemindahan kode prototipe lama (`godot/scripts/*`) ke modul adalah tugas G1-A1 di langkah pertama; agen lain tidak menyunting file lama itu.

### Aturan modul Godot
- Satu modul = satu folder `godot/modules/<nama>/` berisi skrip, scene, dan sumber daya milik modul itu saja.
- Antar modul berkomunikasi lewat antarmuka tertulis dan sinyal bus yang disediakan G1-A1 di `godot/core/`. Jangan memanggil internal modul lain.
- Dua agen tidak menyunting file yang sama. File `.tscn` dan `.tres` dianggap milik modulnya; jangan membuat scene bersama.
- Mekanisme pendaftaran modul (agar tidak ada file bersama yang disunting banyak agen) dirancang G1-A1. Sebelum ada, tulis antarmuka sementara (stub) di foldermu dan catat di laporan.

## Kontrak antar modul
- Antarmuka antar modul ditulis di `docs/ARCHITECTURE.md` (G1-A1) dan dokumen modul masing-masing.
- Butuh perubahan kontrak atau butuh sesuatu dari agen lain: tulis usulan di `docs/CONTRACT_CHANGES.md` (tambah di bawah, jangan menghapus entri lain), kerjakan bagian yang tidak bergantung padanya, dan beri tahu Ron.

## Git
- Branch: `agent/g1-a<N>-nama` (contoh `agent/g1-a3-dunia`).
- Satu PR per agen ke `main` (G1-A1 boleh lebih dari satu: PR pertamanya harus kecil dan cepat di-merge). **Jangan push langsung ke main. Jangan push tanpa persetujuan Ron.**
- Jangan mengomit rahasia (hanya `.env.example`). Jangan menambah file biner besar tanpa persetujuan Ron.
- Teks untuk pemain berbahasa Indonesia; identifier berbahasa Inggris.

## Privasi dan data
- Jangan memasukkan data pribadi warga (nama pemilik rumah, penghuni) ke data game atau uji.
- Jangan menulis kode pelacakan orang atau kendaraan pribadi.
- Hormati lisensi dan syarat penggunaan sumber data (OSM ODbL, Open-Meteo, BMKG). Jangan mengasumsikan; periksa dan catat.

## Definisi selesai
- Uji otomatis untuk bagian yang bisa diuji lulus.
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
