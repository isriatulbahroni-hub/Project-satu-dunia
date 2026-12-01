# Konvensi

Berlaku untuk semua agen. Singkat dengan sengaja.

## Penamaan
- File dan folder: `snake_case` (`weather_system.gd`).
- `class_name` hanya bila memang perlu dipakai lintas file; nama `PascalCase`.
- Konstanta `UPPER_SNAKE`, variabel dan fungsi `snake_case`, fungsi privat diawali `_`.
- Sinyal: bentuk lampau atau kejadian (`weather_changed`, `place_interacted`).
- Identifier dan komentar teknis boleh bahasa Inggris atau Indonesia, asal konsisten dalam satu file. **Teks yang dilihat pemain berbahasa Indonesia.**

## GDScript
- Beri tipe pada variabel dan parameter bila jelas (`var speed: float`).
- Data yang sering berubah (spesifikasi kendaraan, jadwal NPC, tabel cuaca) disimpan sebagai data (`.tres` atau JSON), bukan hardcode.
- Tidak ada keadaan global selain autoload `EventBus` dan `ModuleHost`. Autoload baru butuh persetujuan lewat CONTRACT_CHANGES.
- Jangan menambah pemanggilan jaringan ke luar di modul render.
- Tata letak UI memakai anchor/container, bukan posisi piksel tetap.

## Uji
- Uji berupa skrip `tests/<modul>/test_*.gd` yang `extends SceneTree`, mencetak hasil, dan memanggil `quit(1)` bila gagal.
- Jalankan semua: Windows `godot/tests/run_tests.ps1`, Linux/macOS `godot/tests/run_tests.sh` (atur variabel `GODOT` ke program Godot).
- Logika murni (matematika, jadwal, aturan) ditulis sebagai fungsi yang bisa diuji tanpa tampilan.

## Kontrak antar modul
- Antarmuka ditulis di dokumen modul (`docs/modules/*.md`) dan ringkasannya di `docs/ARCHITECTURE.md`.
- Butuh perubahan: tambah entri di `docs/CONTRACT_CHANGES.md` (format di dalam berkas itu), jangan menyunting kode modul lain.

## Git
- Branch `agent/g1-a<N>-nama`, satu PR per agen, tidak push langsung ke `main`.
- Pemindahan file memakai `git mv`. Pisahkan commit pemindahan dari commit perubahan isi bila mungkin.
- Tidak ada rahasia di repo. Tidak ada file biner besar tanpa persetujuan Ron.
