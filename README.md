# Nusantara — Simulasi Dunia Hidup

Prototipe gameplay Jakarta Pusat. Jalan, footprint bangunan, dan lokasi usaha di area Sarinah–Thamrin berasal dari data OpenStreetMap (OSM). Proyek memakai renderer Compatibility agar lebih sesuai dengan perangkat grafis terintegrasi.

## Proyek Godot

1. Buka Godot 4.7.2.
2. Pilih **Import** atau **Scan**, lalu pilih `godot/project.godot`.
3. Jalankan proyek dengan **F6** (scene utama) atau **F5**.

### Ekspor Web dan Vercel

Preset ekspor Web memakai mode single-thread agar dapat berjalan di hosting statis tanpa header cross-origin khusus. Pastikan template ekspor Godot 4.7.2 sudah terpasang, lalu jalankan perintah berikut dari root repositori:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --export-release Web build\web\index.html
```

`vercel.json` mengarahkan Vercel untuk menyajikan hasil ekspor dari `godot/build/web`. Hubungkan repositori ini ke Vercel dan deploy ulang setelah ekspor dibuat. Untuk pembaruan berikutnya, ekspor ulang ke folder yang sama lalu commit hasil ekspor bersama perubahan game. Simpanan `user://` di browser bergantung pada izin penyimpanan situs/browser.

Kontrol:

- `W`, `A`, `S`, `D` / tombol panah: berjalan
- `Shift`: berlari
- `E`: ambil pesanan di dekat motor atau beli makanan Rp8.000 di toko pilihan
- `T`: ganti cuaca (cerah, hujan ringan, hujan lebat); cuaca berubah otomatis setiap menit
- Ikuti garis rute di minimap menuju penanda untuk menyelesaikan pesanan dan menerima Rp25.000

Minimap menampilkan jalan, bangunan, lokasi usaha, kendaraan, dan pejalan kaki dari OSM. Kotak jingga menandai kendaraan; titik krem menandai pejalan kaki. Rute kurir dihitung pada jaringan jalan dan diperbarui saat pemain bergerak.

Lalu lintas kendaraan dan pejalan kaki bergerak mengikuti rute pada jaringan jalan OSM. Jumlahnya dibatasi agar tetap ringan; model kendaraan dan karakter masih berbentuk sederhana.

Rasa lapar berkurang seiring waktu dan mengurangi kecepatan saat habis. Saldo, lapar, cuaca, posisi pemain, dan status pekerjaan disimpan otomatis di `user://nusantara_save.cfg`.

## Data peta OSM

Peta permainan saat ini adalah satu potongan area Sarinah–Thamrin, bukan seluruh Indonesia. Jalan dan footprint bangunan mengikuti data peta; tinggi bangunan yang tidak tercatat dibuat perkiraan. Nama dan lokasi usaha hanya muncul jika tersedia di OSM. Bentuk 3D masih sederhana, bukan model atau foto bangunan asli.

Kredit: [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Data OSM dan basis data turunan tunduk pada [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

Untuk memperbarui potongan peta, jalankan dari folder proyek:

```powershell
python tools\import_osm.py --bbox 106.8175,-6.1925,106.8285,-6.1815 --output godot\data\central_jakarta_map.json
```

Importer membutuhkan koneksi internet untuk mengunduh snapshot OSM.

Uji konektivitas rute OSM dari PowerShell:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/test_osm_navigation.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/test_osm_buildings.gd
```

## Preview browser

Preview browser lama masih tersedia di `index.html`, tetapi berbeda dari game Godot dan bukan halaman yang digunakan deployment Vercel ketika hasil ekspor Web tersedia.
