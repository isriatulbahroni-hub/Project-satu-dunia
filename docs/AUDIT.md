# Audit Prototipe (G1-A1)

Tanggal: 2 Des 2026. Dibuat oleh G1-A1 **tanpa menjalankan Godot**. Semua temuan berasal dari membaca kode dan uji, bukan dari menjalankannya.

## Yang saya baca penuh
`godot/scripts/main.gd` (~39 KB), `godot/scripts/osm_city.gd` (~43 KB), `godot/tests/test_gameplay_features.gd`, `godot/tests/test_osm_navigation.gd`, `godot/project.godot`, `godot/export_presets.cfg`, `godot/scenes/main.tscn`, `README.md` lama.

## Yang belum saya baca
`osm_minimap.gd`, `osm_minimap_static_layer.gd`, `shaders/jakarta_sky.gdshader`, `tests/test_osm_buildings.gd`, `tests/gameplay_test_driver.gd` (67 byte; dugaan: hanya `extends` ke `main.gd`), `tools/import_osm.py`, `.gitignore`, isi `godot/data/central_jakarta_map.json`. Pemilik modul terkait wajib membacanya sendiri.

## Inventaris

| Bagian | Isi | Catatan |
|---|---|---|
| `scripts/main.gd` | Lingkungan dan langit, pemain dan kamera, hujan, HUD, kontrol sentuh, cuaca live + cache, perhitungan matahari dan bulan, simpan/muat posisi, info tempat | Satu file menangani 7 tanggung jawab |
| `scripts/osm_city.gd` | Muat data peta (snapshot, cache, unduhan Overpass), normalisasi, mesh tanah/jalan/bangunan/atap, graf jalan (AStar3D) dan `find_route`, penanda tempat | Satu file menangani peta sampai mesh |
| `scripts/osm_minimap*.gd` | Peta mini (sinyal `activated`, zoom, pinch) | Belum dibaca penuh |
| `shaders/jakarta_sky.gdshader` | Langit | Belum dibaca |
| `tests/` | 3 skrip uji + driver | Lihat temuan uji |
| `tools/import_osm.py` | Impor data OSM ke JSON | Belum dibaca |
| `data/central_jakarta_map.json` | Satu potongan Sarinah–Thamrin, ~1 MB | Dimuat sekaligus |
| `build/web/` | Hasil ekspor web, `.wasm` ~39 MB | Ikut tersimpan di Git |
| `index.html` (root) | Prototipe browser lama (Three.js) | Itu yang disajikan Vercel sekarang |

## Temuan

1. **README lama basi.** README lama menyebut pesanan kurir, saldo, rasa lapar, serta lalu lintas dan pejalan kaki. Semua itu tidak ada di kode. Uji `test_gameplay_features.gd` malah memastikan **tidak ada** agen lalu lintas/pejalan kaki buatan (`_has_fake_agents`). Kesimpulan: fitur itu sengaja dihapus. README baru sudah memperbaikinya. Sisa: `find_route` di `osm_city.gd` masih ada tetapi tidak dipakai game.
2. **Kode mati di `osm_city.gd`.** `_append_facade_details`, `_append_roof_parapet`, `_append_rooftop_unit`, `_add_mosque_rooftop_features`, `_inset_building_polygon` tidak punya pemanggil (pencarian kode hanya menemukan definisinya). Penghitung terkait (`facade_window_count`, `rooftop_unit_count`, `mosque_dome_count`, `stepped_building_count`) juga tidak terisi. Artinya jendela, parapet, unit atap, dan kubah masjid belum aktif; bangunan sekarang dinding polos dengan atap. Belum diketahui apakah dimatikan sengaja (performa) atau belum selesai.
3. **Peta diunduh di setiap klien.** `osm_city.gd` mengunduh dari server Overpass publik (`overpass.openstreetmap.fr`) tiap kali cache lebih tua dari 6 jam. Untuk dunia bersama ini tidak cocok: hasil bisa beda antar pemain, membebani layanan publik, dan kebijakan pemakaiannya perlu diperiksa. Rekomendasi: hapus unduhan live; data hanya dari pipeline (G1-A2).
4. **Cuaca diambil di setiap klien.** `main.gd` memanggil Open-Meteo tiap 15 menit dari tiap klien. Untuk dunia bersama cuaca harus dari server. Syarat pemakaian Open-Meteo (termasuk soal pemakaian komersial) perlu diperiksa.
5. **Koordinat.** Titik asal tetap di Jakarta dengan proyeksi sederhana; presisi float32 Godot menurun jauh dari titik asal. Tidak bisa dipakai untuk wilayah luas tanpa strategi (lihat ADR 0001).
6. **Dunia tidak bisa di-stream.** Tanah berupa kotak datar 1500 m, semua jalan sedatar, seluruh bangunan jadi satu mesh dan satu bentuk tabrakan besar.
7. **Nilai tertanam.** Lintang/bujur Jakarta di `main.gd`, tata letak HUD berbasis piksel 1280x720, teks Indonesia langsung di kode.
8. **Simpan.** Hanya posisi pemain, di `user://nusantara_save.cfg`. Cache cuaca dan peta juga di `user://`.
9. **Uji terikat ke internal `main.gd`.** `test_gameplay_features.gd` memanggil fungsi dan variabel privat `main.gd` lewat `call()`/`get()` (misalnya `_toggle_minimap`, `_solar_position`, `weather_source`). Memindahkan kode tanpa memperbarui uji akan mematahkannya.
10. **Ekspor.** Hanya preset Web, tanpa dukungan thread (jadi tidak butuh header khusus di Vercel). Tidak ada preset Android. Renderer Compatibility untuk semua platform.
11. **Dua tampilan.** Root repo masih berisi `index.html` Three.js lama; Vercel menyajikan itu, bukan versi Godot.

## Yang belum diketahui
Apakah prototipe berjalan baik, berapa FPS di laptop atau HP, dan apakah ketiga uji lulus saat ini. Tidak ada yang saya jalankan.
