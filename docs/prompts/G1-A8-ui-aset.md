# G1-A8: UI, aset, dan performa laptop/HP

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 4**, tetapi **menyunting `main.gd` hanya setelah PR G1-A7 di-merge**. Kamu paling akhir karena mengumpulkan kebutuhan aset dari semua modul.

## Tujuan
Modul `godot/modules/ui/` dan jalur aset, supaya game bisa dimainkan di laptop dan HP dengan antarmuka yang jelas, dan aset 3D (Blender, sumber lain) masuk ke Godot dengan standar yang sama.

## Tugas
0. **Migrasi lebih dulu.** Pindahkan `godot/scripts/osm_minimap.gd` dan `osm_minimap_static_layer.gd` ke `godot/modules/ui/` dengan `git mv`, lalu pindahkan HUD, kontrol sentuh, dan notifikasi dari `main.gd` (`_build_hud`, `_layout_hud`, `_build_mobile_controls`, `_handle_mobile_touch`, toast) tanpa mengubah perilaku. Pindahkan dan perbarui uji minimap dan sentuh dari `test_gameplay_features.gd` dan `test_osm_navigation.gd` ke `godot/tests/ui/`. Baca dulu file yang belum diaudit (lihat `docs/AUDIT.md`). PR terpisah untuk pemindahan murni.
1. **UI**: rapikan HUD (jam, cuaca, uang, bensin saat mengemudi), menu utama, pengaturan, notifikasi, peta mini dan peta besar. Teks pemain berbahasa Indonesia. Ganti posisi piksel yang dikodekan keras dengan tata letak yang menyesuaikan layar (anchor/container).
2. **Input**: satu sistem InputMap untuk papan ketik/mouse/gamepad (laptop) dan sentuh (HP). Sepakati nama aksi dengan G1-A4 dan G1-A7.
3. **Profil kualitas**: Rendah/Menengah/Tinggi dengan pengaturan jelas (jarak pandang, bayangan, kepadatan NPC, resolusi). Verifikasi batasan renderer: proyek memakai Compatibility; jelaskan apa yang tersedia di laptop dan HP, dan tambahkan preset ekspor Android bila sesuai.
4. **Anggaran performa**: target FPS laptop dan HP (usulkan angka), cara mengukurnya (monitor performa Godot, scene uji), dan cara melaporkannya.
5. **Standar aset** di `docs/modules/ui-assets.md`: format (.glb), penamaan, struktur folder, anggaran poligon dan tekstur per jenis (kendaraan, bangunan, prop, karakter), aturan LOD, ukuran tekstur untuk HP, ukuran berkas untuk web.
6. **Pipeline aset** di `tools/asset-pipeline/`: skrip pemeriksa model/tekstur terhadap standar (bisa dijalankan di CI), dan panduan ekspor dari Blender.
7. **Mobil Chiron** (`nikora_chiron.blend`): daftar periksa agar sesuai standar (tanpa mengubah file biner).
8. **Katalog aset**: kumpulkan daftar kebutuhan aset dari dokumen semua modul menjadi satu katalog berprioritas.
9. **Aksesibilitas dasar**: ukuran teks, kontras, penugasan ulang tombol.

## Di luar lingkup
UI ekonomi/properti/pemilihan (gelombang 3 dan 4), pembuatan aset 3D itu sendiri.

## Selesai bila
Perilaku UI prototipe terjaga setelah dipindah; skrip pemeriksa aset punya uji; standar dan katalog tertulis; kode UI yang belum dijalankan ditandai; anggaran performa terdokumentasi beserta cara mengukurnya.
