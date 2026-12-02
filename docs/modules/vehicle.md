# Modul Kendaraan (G1-A4)

## Tujuan
Mobil dan motor yang bisa dikemudikan di dunia bersama, ringan untuk laptop dan HP. Status: **kerangka dengan scene uji**. Logika murni (bahan bakar, katalog, kerusakan) punya uji dan sudah lulus di CI. Fisika punya uji asap otomatis, tetapi rasa berkendara **belum dinilai secara visual**.

## Keputusan fisika
Dipilih **fisika raycast sendiri** (`RigidBody3D` + `RayCast3D` per roda), bukan `VehicleBody3D` bawaan.
- Alasan: gaya tiap roda (pegas, redaman, traksi, rem) bisa diatur per kelas dan per kondisi permukaan (kering/basah/banjir), dan lebih mudah direplikasi lewat jaringan.
- Kekakuan pegas dan redaman dihitung dari massa kelas (`sag_m` = penurunan saat diam), jadi bus dan motor tidak memakai angka yang sama.
- Risiko: lebih banyak penyetelan manual. Jika hasilnya buruk, fallback ke `VehicleBody3D` tanpa mengubah katalog, tangki, atau kerusakan.

## Mencoba di Godot (scene uji)
Buka `godot/` di Godot 4.7.2, buka `modules/vehicles/dev/test_drive.tscn`, tekan **F6**.
- Panah: gas dan belok. Spasi: rem.
- Angka 1-6: ganti kelas (mobil, pikap, angkot, bus, truk, motor).
- B: jalan basah/kering. R: ulang dari titik awal.
- Ada dinding 60 m di depan untuk menguji tabrakan (kerusakan belum tersambung ke fisika).
- Motor sementara memakai empat titik roda rapat agar tidak terguling; keseimbangan dua roda belum dibuat.

## Isi folder `godot/modules/vehicles/`
| Berkas | Fungsi |
|---|---|
| `data/vehicle_classes.json` | Enam kelas: mobil penumpang, pikap, angkot, bus, truk, motor. Angka perkiraan awal. |
| `vehicle_catalog.gd` | Memuat dan memvalidasi kelas; `grip_for(spec, kondisi)`. |
| `fuel_tank.gd` | Konsumsi, pengisian, jangkauan, kuotasi biaya. Kosong = mogok. |
| `damage_state.gd` | Kerusakan bodi, keausan mesin dan ban, pengali tenaga dan grip, biaya perbaikan, `to_dict()/from_dict()`. |
| `raycast_vehicle.gd` | Fisika raycast: pegas, redaman, gaya gerak, rem, redaman gelincir samping. Belum memakai `DamageState`. |
| `dev/test_drive.gd` + `.tscn` | Scene uji berkendara (alat pengembang). |
| `module.gd` | Titik masuk; barisnya di `module_registry.gd` masih dikomentari. |

## Cara menjalankan uji
```
GODOT=/jalur/ke/godot bash godot/tests/run_tests.sh
GODOT=/jalur/ke/godot bash godot/tests/vehicles/check_vehicle_tests.sh   # lebih ketat
```
Uji milik modul di `godot/tests/vehicles/`: `test_fuel_and_catalog.gd`, `test_damage_state.gd`, `test_scripts_load.gd`, `test_drive_smoke.gd`.
`test_drive_smoke.gd` memuat scene uji dan memeriksa: mobil bertumpu di lantai, diam tanpa gas, melaju dan memakai bahan bakar bila digas, melambat bila direm. Ambangnya longgar; merahnya berarti fisika rusak total.

## Antarmuka publik
- `VehicleCatalog.load_from_file()`, `get_spec(id)`, `make_tank(id)`, `grip_for(spec, condition)`.
- `FuelTank.consume_distance(m, load)`, `fill(l)`, `is_empty()`, `range_km()`, `quote_cost(l, harga_per_liter)`.
- `DamageState.apply_impact(kecepatan_ms, massa_kg)`, `add_distance(m, jalan_rusak, banjir)`, `performance_factor()`, `grip_factor()`, `repair_cost_idr(tarif)`, `repair_all()`.
- `RaycastVehicle.setup(spec, tank)`; masukan: `throttle`, `steer`, `brake`; `surface_condition` = `"dry"|"wet"|"flooded"` (dari modul cuaca; sementara stub). Roda: anak `RayCast3D` di grup `vehicle_wheels` dengan meta `steer` / `drive`.
- SPBU dan bengkel: harga datang dari server. Klien hanya menghitung perkiraan; uang ditentukan server.

## Persyaratan impor model (mis. mobil Chiron dari Blender)
- Format `.glb`; 1 unit = 1 meter; sumbu depan mengarah -Z (konvensi Godot).
- Pivot di tengah lantai antara roda. Simpul bernama `body`, `wheel_fl`, `wheel_fr`, `wheel_rl`, `wheel_rr`.
- LOD: `_LOD0`, `_LOD1`, `_LOD2`; tabrakan memakai bentuk sederhana terpisah.
- Catatan hukum: Chiron adalah merek dan desain Bugatti. Periksa izin merek/desain sebelum rilis publik, atau pakai desain orisinal terinspirasi.

## Kebutuhan aset (bukan dibuat Claude)
- Model 3D enam kelas (+ interior sederhana), rig roda.
- Suara: mesin per kelas (idle, putaran naik), klakson, rem, ban di aspal basah, suara benturan.
- Efek: asap knalpot, debu, percikan air hujan/banjir, asap mesin rusak.

## Usulan kontrak (menunggu persetujuan Ron)
Lihat `docs/CONTRACT_CHANGES.md`: replikasi jaringan (ke G1-A5), antarmuka naik/turun (ke G1-A7), sinyal EventBus (ke G1-A1).

## Keterbatasan
- Rasa berkendara (grip, belokan, guncangan) belum dinilai manusia; angka fisika perlu disetel setelah dicoba di scene uji.
- Kendali sentuh/miring untuk HP dan kamera final belum ada (scene uji hanya keyboard).
- Keseimbangan motor dua roda belum dibuat.
- Naik/turun kendaraan belum dibuat; menunggu jawaban G1-A7.
- `DamageState` belum disambungkan ke `RaycastVehicle`.
- `FuelTank` belum punya `to_dict()/from_dict()`.
- Angka kelas kendaraan dan kerusakan perlu ditinjau dan disetel.
