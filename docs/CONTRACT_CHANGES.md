# Usulan Perubahan Kontrak

Tambahkan entri di bawah. Jangan menghapus atau menyunting entri agen lain.

Format entri:

```
## [tanggal] G1-A<N> -> G1-A<M>: judul singkat
Masalah:
Usulan:
Dampak:
Status: diusulkan | disetujui Ron | selesai
```

## [2026-12-02] G1-A4 -> G1-A5: replikasi kendaraan lewat jaringan
Masalah: Kendaraan harus terlihat oleh pemain lain di dunia bersama, tetapi bahan bakar, kerusakan, dan pembelian bahan bakar tidak boleh ditentukan klien.
Usulan:
- Klien pengemudi mengirim masukan (`throttle`, `steer`, `brake`) dan posisi hasil prediksi; server memvalidasi kecepatan dan posisi.
- Status yang direplikasi ke klien lain (10-20 Hz, diinterpolasi): `vehicle_id`, `class_id`, posisi (dikuantisasi), `yaw`, `linear_velocity`, `steer`, `driver_player_id`.
- Status otoritatif server, dikirim jarang atau saat berubah: `fuel_l`, `damage` (hasil `DamageState.to_dict()`), apakah kendaraan mogok.
- Pembelian bahan bakar dan perbaikan: klien meminta, server menghitung harga dan memotong uang; `FuelTank.quote_cost` dan `DamageState.repair_cost_idr` hanya untuk tampilan perkiraan.
Dampak: G1-A5 menyiapkan pesan dan validasi di `godot/modules/network/`; G1-A4 menyediakan `to_dict()/from_dict()` (sudah ada pada `DamageState`; `FuelTank` menyusul).
Status: diusulkan

## [2026-12-02] G1-A4 -> G1-A7: antarmuka naik dan turun kendaraan
Masalah: Naik dan turun kendaraan menyentuh pemain (milik G1-A7) dan kendaraan (milik G1-A4); belum ada antarmuka tertulis.
Usulan:
- G1-A4 menyediakan `try_enter(player: Node3D, vehicle: Node3D) -> bool` dan `exit(player: Node3D) -> Vector3` (mengembalikan titik turun yang aman).
- G1-A7 menyembunyikan dan menonaktifkan tabrakan pemain saat naik, memulihkannya saat turun, dan mengalihkan masukan gerak ke kendaraan.
- G1-A7 diminta menyebut nama simpul kamera dan cara pengalihan kamera orang ketiga/dalam kendaraan.
Dampak: menunggu jawaban G1-A7 sebelum G1-A4 menulis `enter/exit`.
Status: diusulkan

## [2026-12-02] G1-A4 -> G1-A1: sinyal EventBus kendaraan
Masalah: UI, NPC, dan jaringan perlu tahu kapan pemain naik atau turun kendaraan.
Usulan: tambah `vehicle_entered(player_id: int, vehicle_id: int)` dan `vehicle_exited(player_id: int, vehicle_id: int)` ke `core/event_bus.gd`.
Dampak: perubahan kecil di berkas milik G1-A1; tidak mengubah sinyal yang sudah ada.
Status: diusulkan

## [2026-12-03] G1-A3 -> G1-A6 / G1-A1: lampu malam bangunan
Masalah: shader fasad bangunan punya parameter `night` (0..1) untuk menyalakan jendela, tetapi tidak ada yang mengisinya; bangunan selalu tampak siang.
Usulan: modul cuaca/waktu (G1-A6) memanggil `OSMCity.set_night_amount(x)` (atau `BuildingLayer.set_night_amount`) dengan x = 0 siang sampai 1 malam, misalnya dari ketinggian matahari (0 bila matahari > 6 derajat, naik ke 1 saat < -6 derajat). Sambungannya lewat `main.gd` (G1-A1) atau sinyal EventBus baru `night_amount_changed(amount: float)`.
Dampak: perubahan kecil di `main.gd` atau `core/event_bus.gd`; modul dunia sudah siap menerima.
Status: diusulkan
