# G1-A8: UI, aset, dan performa laptop/HP

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 4**. Kamu paling akhir karena mengumpulkan kebutuhan aset dari semua modul.

## Tujuan
Modul `godot/modules/ui/` dan jalur aset, supaya game bisa dimainkan di laptop dan HP dengan antarmuka yang jelas, dan aset 3D (Blender, sumber lain) masuk ke Godot dengan standar yang sama.

## Tugas
1. **UI**: mulai dari HUD, kontrol sentuh, dan peta mini prototipe (sudah dipindah G1-A1). Rapikan: HUD (jam, cuaca, uang, bensin saat mengemudi), menu utama, pengaturan, notifikasi, peta mini dan peta besar. Teks pemain berbahasa Indonesia. Hilangkan posisi piksel yang dikodekan keras demi tata letak yang menyesuaikan layar.
2. **Input**: satu sistem InputMap untuk papan ketik/mouse/gamepad (laptop) dan sentuh (HP). Sepakati nama aksi dengan G1-A4 dan G1-A7.
3. **Profil kualitas**: Rendah/Menengah/Tinggi dengan pengaturan jelas (jarak pandang, bayangan, kepadatan NPC, resolusi). Catat batasan renderer: proyek memakai Compatibility, dan ekspor web memakai renderer itu; jelaskan apa yang tersedia di laptop dan HP.
4. **Anggaran performa**: target FPS laptop dan HP (usulkan angka), cara mengukurnya (monitor performa Godot, scene uji), dan cara melaporkannya.
5. **Standar aset** di `docs/modules/ui-assets.md`: format (.glb), penamaan, struktur folder, anggaran poligon dan tekstur per jenis (kendaraan, bangunan, prop, karakter), aturan LOD, ukuran tekstur untuk HP, ukuran berkas untuk web.
6. **Pipeline aset** di `tools/asset-pipeline/`: skrip pemeriksa model/tekstur terhadap standar (bisa dijalankan di CI), dan panduan ekspor dari Blender.
7. **Mobil Chiron** (`nikora_chiron.blend`): daftar periksa agar sesuai standar (tanpa mengubah file biner).
8. **Katalog aset**: kumpulkan daftar kebutuhan aset dari dokumen semua modul menjadi satu katalog berprioritas, supaya jelas aset apa yang dibuat lebih dulu.
9. **Aksesibilitas dasar**: ukuran teks, kontras, penugasan ulang tombol.

## Di luar lingkup
UI ekonomi/properti/pemilihan (gelombang 3 dan 4), pembuatan aset 3D itu sendiri.

## Selesai bila
Skrip pemeriksa aset punya uji lulus; standar dan katalog tertulis; kode UI yang belum dijalankan ditandai; anggaran performa terdokumentasi beserta cara mengukurnya.
