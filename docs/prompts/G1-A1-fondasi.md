# G1-A1: Fondasi dan perapihan kode

Baca dulu `docs/prompts/G1-ATURAN.md`. Kamu mulai di **langkah 1**, sebelum agen lain.

## Tujuan
Mengubah prototipe yang menumpuk di beberapa file besar menjadi modul-modul yang bisa dikerjakan 8 Claude tanpa bentrok, dan menetapkan arsitektur.

## Tugas
Kerjakan sebagai **PR kecil berurutan**. PR 1 (pemecahan kode) harus cepat dan aman agar bisa di-merge sebelum agen lain mulai.

### PR 1: pecah prototipe tanpa mengubah perilaku
1. **Audit**: baca `godot/scripts/*` (terutama `main.gd` sekitar 39 KB dan `osm_city.gd` sekitar 43 KB), `godot/tests/*`, `README.md`. Catat apa yang bekerja. Catat juga ketidaksesuaian: README lama menyebut pesanan kurir, saldo, dan rasa lapar, dan ada `test_gameplay_features.gd`, tetapi fitur itu tidak terlihat di `main.gd`. Tulis temuanmu di `docs/AUDIT.md`.
2. **Pecah** menjadi modul di `godot/modules/`: cuaca dan matahari/bulan ke `weather/`, pemain dan kamera ke `characters/`, HUD, kontrol sentuh, dan peta mini ke `ui/`, pemuatan data OSM dan pembangunan kota ke `world/`. `main.gd` menjadi pemuat tipis. Simpan/muat game ke `godot/core/`.
3. **Perilaku harus sama persis.** Jalankan uji yang ada bila bisa. Jika tidak bisa dijalankan, katakan jelas di PR.
4. Pindahkan uji lama ke `godot/tests/<modul>/` dan buat `godot/tests/run_all.gd`.

### PR berikutnya
5. **ADR** di `docs/adr/`: arsitektur klien dan server dunia bersama (siapa memutuskan apa, jaringan, protokol), pilihan bahasa, strategi streaming chunk, sistem koordinat (lintang/bujur ke meter), profil renderer, dan cara menampilkan hasil di Vercel (usulan: CI mengekspor build web ke branch khusus). Sebutkan alternatif yang ditolak.
6. **`godot/core/`**: bus sinyal antar modul, tipe bersama (ID entitas, waktu dunia, koordinat), mekanisme pendaftaran modul tanpa file bersama yang disunting banyak agen.
7. **Konvensi**: penamaan, struktur, cara menulis kontrak, standar GDScript singkat.
8. **CI** di `.github/`: jalankan uji Godot headless bila memungkinkan, plus lint Python. Tulis jelas apa yang tidak bisa dicek CI.
9. **Git LFS dan `.gitignore`** untuk aset biner. Soal `godot/build/web` (ekspor web berisi file `.wasm` 39 MB yang ikut tersimpan di Git): **jangan dihapus sebelum Ron memutuskan** cara menampilkan hasil di Vercel; usulkan pengganti (build otomatis).
10. **`docs/ARCHITECTURE.md`**: peta modul, alur data dari peta sampai pemain melihat dunia, tabel kontrak antar modul.

## Di luar lingkup
Fitur baru. Ini perapihan dan fondasi saja.

## Selesai bila
Prototipe berperilaku sama setelah dipecah (atau dinyatakan jelas bila belum diverifikasi), setiap modul punya folder dan pemilik, ADR dan konvensi tertulis, dan agen lain bisa mulai di modulnya.
