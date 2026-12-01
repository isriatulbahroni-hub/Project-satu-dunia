# Pipeline data peta (G1-A2)

Mengubah data OpenStreetMap menjadi **chunk** berukuran tetap yang dimuat bertahap oleh game (G1-A3), bukan satu berkas besar.

## Cara menjalankan

Hanya Python 3.9+ (pustaka standar). Dari akar repo:

```
python3 tools/build_chunks.py                                  # area pilot bawaan, unduh dari Overpass
python3 tools/build_chunks.py --bbox 106.805,-6.2075,106.835,-6.1775
python3 tools/build_chunks.py --osm-file berkas.osm            # tanpa jaringan
python3 tools/build_chunks.py --legacy-json godot/data/central_jakarta_map.json   # konversi snapshot lama
python3 -m unittest discover -s tools/tests -v                 # uji
```

Keluaran (bawaan `godot/data/chunks/`): `index.json`, `chunks/<x>_<y>.json`, `quality_report.json`. Hasilnya **deterministik**: masukan sama, berkas sama persis (tanpa cap waktu).

Pembatas area: `--max-area-km2` (bawaan 25) menolak bbox terlalu besar agar bisa jalan di laptop biasa. Area pilot bawaan sekitar 11 km2 (Sarinah-Thamrin diperluas) dan dibagi menjadi tile 0,02 derajat.

## Grid dan ukuran chunk

- Grid **global dan tetap**, tidak bergantung pada area yang diproses: `x = floor((bujur - 94.0) / 0.0045)`, `y = floor((lintang + 12.0) / 0.0045)`. Memperluas area tidak mengubah ID maupun isi chunk yang sudah ada. `y` bertambah ke utara.
- Ukuran **0,0045 derajat, sekitar 500 m** (usulan ADR 0001). Alasan: koordinat lokal chunk kecil (di bawah sekitar 400 m dari pusat) sehingga presisi float32 Godot aman; chunk Jakarta Pusat berukuran puluhan sampai ratusan KB (terbesar 224 KB pada snapshot lama), cukup kecil untuk dimuat per frame; jari-jari muat 3x3 chunk sekitar 1,5 km.
- Di Indonesia (lintang 11 S sampai 6 U) lebar chunk berkisar 490-500 m. Nilai pastinya ada di `bounds` tiap chunk.
- **Proyeksi**: equirectangular lokal per chunk, titik asal = pusat chunk (`origin` = [lintang, bujur]). Sumbu: x ke timur, z ke selatan (utara = -z), meter. Konstanta sama dengan prototipe: 111132 m per derajat lintang, 111320 m * cos(lintang asal) per derajat bujur. Konversi balik ada di `unproject()` pada `tools/build_chunks.py`.

## index.json

```
{ "schema": 1, "source": "OpenStreetMap", "license": "...ODbL 1.0", "attribution": "...",
  "input": "overpass" | "osm-file" | "legacy-json", "note": "", "bbox": [w,s,e,n] | null,
  "grid": { origin_lat, origin_lon, step_deg, nominal_size_m, chunk_id, projection, axes, ... },
  "chunks": [ { "x", "y", "file": "chunks/<x>_<y>.json", "bytes",
                "counts": {roads, buildings, places, landcover} } ] }   // urut (x, y)
```
Chunk kosong tidak ditulis. Chunk di tepi bbox bisa terisi sebagian.

## Berkas chunk

```
{ "schema": 1, "chunk": {x, y}, "origin": [lat, lon], "bounds": [barat, selatan, timur, utara],
  "roads": [...], "buildings": [...], "places": [...], "landcover": [...] }
```
Semua daftar urut menurut ID. Koordinat berupa [x, z] meter relatif ke `origin` chunk itu, dibulatkan 2 desimal.

**roads**: `id`, `class` (nilai OSM `highway`), `name`, `lanes` (int atau null), `width` (m), `width_source` (`tag` | `lanes` | `estimated`), `speed_kmh`, `speed_source` (`tag` | `estimated`), `oneway` (`yes` | `reverse` | `no`), `access`, `foot`, `motor_vehicle`, `surface`, `points` [[x,z]...], `shared`.

**buildings**: `id`, `type`, `function` (`residential` | `commercial` | `industrial` | `health` | `education` | `religious` | `civic` | `other`), `name`, `height` (m), `height_source` (`height` | `levels` | `estimated`), `levels`, `min_height`, `min_level`, `part`, `roof_shape`, `roof_height`, `roof_direction`, `roof_orientation`, `roof_color`, `roof_material`, `color`, `material`, `facade_material`, `points` (jejak denah, cincin terbuka, minimal 3 titik). Nama bidang sama dengan snapshot lama agar migrasi G1-A3 mudah.

**places**: `id`, `kind`, `subtype`, `name`, `brand`, `address` {`street`, `block`}, `position` [x,z].
Nilai `kind` wajib: `fuel` (SPBU), `indomaret`, `alfamart`, `hospital`, `puskesmas`, `school`, `mosque`, `market`, `bank`, `atm`, `government`, `transit` (terminal/stasiun/halte). Tambahan: `shop` (minimarket/kios lain), `clinic`, `worship` (ibadah non-Islam).

**landcover**: `id`, `kind` (`paddy` sawah | `farmland` | `orchard` kebun | `forest` | `grass` | `park` | `wetland`), `name` (hanya taman), `points` (cincin terbuka), `shared`.

### Fitur yang melintasi chunk

- **Jalan** ditulis di *setiap* chunk yang dilewatinya (disampel tiap 25 m), dengan geometri penuh dalam koordinat lokal chunk itu. `shared: true` bila muncul di lebih dari satu chunk. Pemuat **harus menghapus duplikat berdasarkan `id`** (atau mengonversi ke koordinat dunia). Dengan begitu sambungan jalan antar chunk tetap utuh.
- **Tutupan lahan** ditulis di setiap chunk yang beririsan dengan kotak batas poligonnya (`shared` sama).
- **Bangunan dan tempat** hanya ditulis di chunk yang memuat titik tengahnya (satu salinan). Bangunan besar bisa menjorok ke chunk tetangga.

## Nilai perkiraan

Nilai yang tidak ada di OSM diisi perkiraan dan **ditandai**: `height_source: "estimated"` (7,5 m, atau 12 m untuk komersial), `width_source: "estimated"` / `"lanes"` (lajur x 3 m), `speed_source: "estimated"` (tabel per kelas jalan di kode). Jumlahnya dilaporkan di `quality_report.json`.

## Privasi

Daftar putih: hanya bidang di atas yang ditulis, jadi tag lain (telepon, email, situs, pemilik, `addr:housenumber`, kontak, dan sebagainya) tidak pernah sampai ke keluaran.
- Nama **bangunan** hanya disimpan bila fungsinya usaha atau fasilitas publik (komersial, industri, kesehatan, pendidikan, ibadah, pemerintahan). Bangunan hunian dan `building=yes` tanpa fungsi publik kehilangan namanya.
- **Alamat** hanya `street` dan `block` (kelurahan/lingkungan); tanpa nomor rumah dan kode pos.
- Nama tempat (usaha dan fasilitas publik) dan nama jalan dipertahankan.
- Diuji di `tools/tests/test_build_chunks.py` (`test_filter_privasi`, `test_alamat_tingkat_blok`).

## Etika sumber dan lisensi

- Data OpenStreetMap, lisensi ODbL 1.0, atribusi "(c) OpenStreetMap contributors" (ada di `index.json`). Paket chunk adalah *Derived Database*: tampilkan atribusi di aplikasi dan bagikan ulang di bawah ODbL bila paketnya didistribusikan.
- Unduhan Overpass: satu permintaan pada satu waktu, jeda `--delay` (bawaan 10 s), tile kecil, percobaan ulang dengan jeda bertahap dan menghormati `Retry-After`, *User-Agent* yang jelas. Tiap hasil disimpan di `tools/.cache/overpass/` (diabaikan Git); permintaan yang sama tidak diulang. Server publik punya kebijakan pemakaian sendiri: periksa sebelum rilis publik atau gunakan server sendiri lewat `--endpoint`.

## Laporan kualitas (`quality_report.json`)

Jumlah fitur unik per kategori, ukuran chunk, jumlah nilai perkiraan, bangunan tanpa tinggi (`buildings_height_estimated`), kategori wajib yang belum ada, konektivitas jalan (komponen, jalan terisolasi), masalah masukan (way dengan simpul hilang, relasi yang dilewati), dan anomali (bangunan di bawah 4 m2 atau di atas 50.000 m2, tinggi terpotong 120 m, jalan di bawah 1 m). Ringkasan dicetak ke layar.

## Keterbatasan yang diketahui

- **Relasi OSM (multipolygon) belum didukung** dan dilewati (jumlahnya dilaporkan). Dampak: bangunan berhalaman dalam dan taman/hutan besar bisa hilang.
- **Pengunduhan Overpass belum pernah dijalankan** (lingkungan pengembangan tidak punya akses ke server itu). Yang teruji: pembacaan OSM XML, ekstraksi, pembagian chunk, privasi, laporan, dan konversi snapshot lama. Pembuat kueri, pembagian tile, cache, dan percobaan ulang hanya diuji bagian pembagian tile-nya.
- Jalan terputus dihitung dari titik yang sama persis; jalan di tepi bbox bisa tampak terisolasi.
- Pengelompokan fungsi bangunan dan kategori tempat berbasis tag OSM sederhana dan belum divalidasi di lapangan.
- Data Indonesia sering tanpa tinggi, lajur, dan kecepatan; sebagian besar akan berupa perkiraan.

## Paket yang sudah ada di repo

`godot/data/chunks/` dibuat dari snapshot lama (`--legacy-json`), area Sarinah-Thamrin saja, supaya G1-A3 punya data untuk dikembangkan sekarang. Isinya kurang kaya: tempat hanya SPBU dan toko, lajur/lebar/kecepatan semuanya perkiraan, tanpa tutupan lahan. Timpa dengan hasil `--bbox` (Overpass) setelah pengunduhan dijalankan. `godot/data/central_jakarta_map.json` dan `tools/import_osm.py` **dibiarkan** sampai G1-A3 bermigrasi.
