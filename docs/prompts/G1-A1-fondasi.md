# G1-A1: Fondasi dan arsitektur

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 1**, sebelum agen lain.

> **Catatan 2 Des 2026:** ruang lingkup disesuaikan di `docs/adr/0002-struktur-modul-dan-migrasi.md`. Pemecahan `main.gd` tidak dilakukan sekaligus (G1-A1 tidak bisa menjalankan Godot dan uji terikat ke internal `main.gd`); pemecahan dialihkan ke pemilik modul. Hasil G1-A1 ada di `docs/status/G1-A1.md`.

## Tujuan
Menetapkan arsitektur dan landasan agar 8 Claude bisa bekerja paralel tanpa bentrok.

## Tugas (ringkasan; status di docs/status/G1-A1.md)
1. Audit prototipe: `docs/AUDIT.md`.
2. ADR: engine dan arsitektur (0001), struktur modul dan migrasi (0002).
3. `godot/core/`: `EventBus`, `ModuleHost`, registri modul.
4. Konvensi (`docs/CONVENTIONS.md`) dan peta arsitektur (`docs/ARCHITECTURE.md`).
5. Skrip uji (`godot/tests/run_tests.*`) dan contoh CI (`docs/ci/godot-tests.yml.contoh`).
6. Persiapan Git LFS (`.gitattributes`); `godot/build/web` tidak dihapus sebelum Ron memutuskan.

## Yang tersisa bagi G1-A1 bila dijalankan lagi
- Memverifikasi (dengan menjalankan Godot) bahwa autoload baru tidak merusak prototipe.
- Memasang workflow CI dari `docs/ci/godot-tests.yml.contoh` ke `.github/workflows/` (butuh izin yang tidak dimiliki konektor sebelumnya), menjalankannya sekali, memperbaikinya, lalu menghapus `continue-on-error`.
- Membuat build web otomatis ke branch `web-build` bila Ron menyetujui.
- Membaca file yang belum diaudit (lihat `docs/AUDIT.md`).
- Mengaktifkan Git LFS bila Ron sudah memasangnya.

## Di luar lingkup
Fitur baru dan pemindahan kode modul orang lain.
