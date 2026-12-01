# Nusantara — Eksplorasi Data Jakarta

Game eksplorasi Jakarta Pusat. Jalan, footprint bangunan, dan lokasi usaha di area Sarinah–Thamrin berasal dari OpenStreetMap (OSM). Proyek memakai renderer Compatibility agar lebih sesuai dengan perangkat grafis terintegrasi.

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

Ekspor Web menampilkan bayangan dinamis dengan jarak bayangan yang dibatasi, mengurangi partikel hujan menjadi 55 (hujan ringan) dan 95 (hujan lebat), serta memakai detail jendela fasad lebih jarang tanpa pantulan tambahan. Interpolasi fisika dan minimap statis membantu menjaga gerakan pemain tetap halus tanpa memperbarui geometri peta setiap frame. Ketuk/klik minimap untuk memperbesar; ketuk/klik lagi untuk menutupnya. Tombol LARI di layar sentuh bekerja sebagai tombol aktif/nonaktif, sedangkan Shift di keyboard tetap ditahan untuk berlari. Kanvas Web menyesuaikan ukuran browser; perangkat layar sentuh mendapat joystick virtual, tombol lari, dan tombol info. Splash screen dan ikon Godot untuk halaman Web dinonaktifkan. Runtime WebAssembly saat ini sekitar 39,5 MB sebelum kompresi, sedangkan data game sekitar 548 KB; mengurangi ukuran runtime lebih jauh memerlukan template ekspor Godot khusus.

Kontrol:

- `W`, `A`, `S`, `D` / tombol panah: berjalan
- `Shift`: berlari
- `E`: tampilkan informasi tempat OSM di dekat pemain
- `T`: minta pembaruan cuaca Jakarta dari Open-Meteo
- Layar sentuh: joystick kiri untuk berjalan, **LARI** untuk berlari, **INFO** untuk melihat tempat OSM

Minimap menampilkan jalan, bangunan, lokasi usaha dari OSM, dan posisi pemain. Tidak ada kendaraan atau pejalan kaki buatan yang ditampilkan sebagai data nyata. Tempat yang dipetakan dapat didekati untuk melihat nama dari OSM.

Jam HUD memakai waktu sistem perangkat yang dikonversi ke WIB dan berjalan pada kecepatan nyata; jam tidak dipercepat. Akurasinya bergantung pada jam perangkat. Posisi pemain disimpan di `user://nusantara_save.cfg`.

## Data peta OSM

Peta permainan saat ini adalah satu potongan area Sarinah–Thamrin, bukan seluruh Indonesia. Jalan dan footprint bangunan mengikuti data OSM. Tinggi memakai tag `height` atau `building:levels` bila ada; jika tidak, nilainya perkiraan dan diberi `height_source: estimated`. Geometri `building:part`, `min_height`, bentuk/arah atap, material, dan warna digunakan jika ditandai OSM. Bentuk atap dan detail fasad yang tidak ada di data tidak dibuat-buat. Snapshot terbaru mencakup 2.257 footprint, tetapi hanya 2 bagian bangunan dan hampir tidak ada tag atap/fasad. Karena itu banyak bangunan tetap berupa massa sederhana; OSM footprint bukan model 3D terukur. Fasad yang benar-benar sesuai perlu sumber model 3D/BIM/fotogrametri tersendiri.

Game mencoba mengambil jalan, bangunan, dan tempat usaha terbaru dari Overpass API saat cache lokal belum berumur enam jam. Cache disimpan di `user://central_jakarta_map_cache.json`. Jika server tidak merespons atau perangkat offline, game memakai cache terakhir; jika belum ada cache, game memakai snapshot bawaan. HUD menandai sumber peta sebagai `LIVE`, `CACHE`, atau `SNAPSHOT`. Server Overpass publik dapat sibuk atau tidak tersedia, jadi `LIVE` tidak dijamin setiap sesi.

Cuaca Jakarta diambil dari kondisi terkini model cuaca [Open-Meteo](https://open-meteo.com/), diperbarui setiap 15 menit dan dapat diminta ulang dengan `T`. Ini data model yang diperbarui berkala, bukan pembacaan sensor per detik. Jika API gagal, kondisi terakhir dari `user://jakarta_weather_cache.json` dipakai dan ditandai `CACHE`; tanpa cache, HUD menampilkan cuaca tidak tersedia dan hujan tidak dibuat-buat. Game tidak menampilkan lalu lintas, pejalan kaki, misi, ekonomi, atau kebutuhan pemain palsu karena belum ada sumber live yang terintegrasi untuk data tersebut.

Posisi matahari, arah bayangan, warna langit, dan intensitas cahaya dihitung dari tanggal/jam perangkat, zona WIB, serta koordinat Jakarta. Posisi bulan dan perkiraan fasenya turut mengatur cahaya malam serta bayangannya; bulan hanya menerangi saat berada di atas horizon, dengan intensitas bergantung pada fase dan cuaca. Jam perangkat harus benar agar pencahayaan akurat. Peta dapat diperbesar dengan roda mouse atau pinch di layar sentuh dan digeser saat diperbesar; tidak ada batas maksimum zoom-in. Data peta dapat memakai cache atau snapshot bawaan saat layanan Overpass tidak tersedia; indikator sumber di HUD membedakan kondisi tersebut dari `LIVE`.

Kredit peta: [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Data OSM dan basis data turunannya tunduk pada [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Kredit cuaca: [Open-Meteo](https://open-meteo.com/).

Untuk memperbarui potongan peta, jalankan dari folder proyek:

```powershell
python tools\import_osm.py --bbox 106.8175,-6.1925,106.8285,-6.1815 --output godot\data\central_jakarta_map.json
```

Importer membutuhkan koneksi internet untuk mengunduh snapshot OSM.

Uji konektivitas rute OSM dari PowerShell:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/test_osm_navigation.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/test_osm_buildings.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/test_gameplay_features.gd
```

## Preview browser

Preview browser lama masih tersedia di `index.html`, tetapi berbeda dari game Godot dan bukan halaman yang digunakan deployment Vercel ketika hasil ekspor Web tersedia.
