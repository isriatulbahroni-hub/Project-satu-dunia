# Modul Kendaraan (G1-A4)

## Tujuan
Mobil dan motor yang bisa dikemudikan di dunia bersama, ringan untuk laptop dan HP. Status: **kerangka**. Logika murni (bahan bakar, katalog, kerusakan) punya uji; fisika dan kendali **belum dijalankan**.

## Keputusan fisika
Dipilih **fisika raycast sendiri** (`RigidBody3D` + `RayCast3D` per roda), bukan `VehicleBody3D` bawaan.
- Alasan: gaya tiap roda (pegas, redaman, traksi, rem) bisa diatur per kelas dan per kondisi permukaan (kering/basah/banjir), dan lebih mudah direplikasi lewat jaringan.
- Risiko: lebih banyak penyetelan manual; belum diuji. Jika hasilnya buruk, fallback ke `VehicleBody3D` tanpa mengubah katalog, tangki, atau kerusakan.

## Isi folder `godot/modules/vehicles/`
| Berkas | Fungsi |
|---|---|
| `data/vehicle_classes.json` | Enam kelas: mobil penumpang, pikap, angkot, bus, truk, motor. Angka perkiraan awal. |
| `vehicle_catalog.gd` | Memuat dan memvalidasi kelas; `grip_for(spec, kondisi)`. |
| `fuel_tank.gd` | Konsumsi, pengisian, jangkauan, kuotasi biaya. Kosong = mogok. |
| `damage_state.gd` | Kerusakan bodi, keausan mesin dan ban, pengali tenaga dan grip, biaya perbaikan, `to_dict()/from_dict()`. |
| `raycast_vehicle.gd` | Fisika raycast. **Belum dijalankan.** Belum memakai `DamageState`. |
| `module.gd` | Titik masuk; barisnya di `module_registry.gd` masih dikomentari. |

## Cara menjalankan uji
```
GODOT=/jalur/ke/godot bash godot/tests/run_tests.sh
```
Uji milik modul: `godot/tests/vehicles/test_fuel_and_catalog.gd` dan `test_damage_state.gd`. Skrip memanggil `--import` dulu agar `class_name` terdaftar.

## Antarmuka publik
- `VehicleCatalog.load_from_file()`, `get_spec(id)`, `make_tank(id)`, `grip_for(spec, condition)`.
- `FuelTank.consume_distance(m, load)`, `fill(l)`, `is_empty()`, `range_km()`, `quote_cost(l, harga_per_liter)`.
- `DamageState.apply_impact(kecepatan_ms, massa_kg)`, `add_distance(m, jalan_rusak, banjir)`, `performance_factor()`, `grip_factor()`, `repair_cost_idr(tarif)`, `repair_all()`.
- `RaycastVehicle.setup(spec, tank)`; masukan: `throttle`, `steer`, `brake`; `surface_condition` = `"dry"|"wet"|"flooded"` (dari modul cuaca; sementara stub).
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
- Fisika, kamera, dan kendali sentuh/miring belum ada atau belum dijalankan.
- Naik/turun kendaraan belum dibuat; menunggu jawaban G1-A7.
- `DamageState` belum disambungkan ke `RaycastVehicle` (benturan dan keausan belum dipanggil dari fisika).
- `FuelTank` belum punya `to_dict()/from_dict()`.
- Angka kelas kendaraan dan kerusakan perlu ditinjau dan disetel.
