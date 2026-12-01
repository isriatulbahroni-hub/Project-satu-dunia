# G1-A2: Pipeline data peta

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 2**, setelah PR G1-A1 di-merge.

## Tujuan
Mengubah data peta nyata menjadi data per potongan (chunk) yang bisa dimuat bertahap oleh game, bukan satu file besar.

## Tugas
1. Tinjau `tools/import_osm.py` (hasilnya `godot/data/central_jakarta_map.json`, sekitar 1 MB, satu potongan Sarinah–Thamrin) dan pertahankan yang berguna.
2. **Format chunk**: bagi area menjadi potongan berukuran tetap (usulkan ukuran dan alasannya) dengan berkas indeks. Tulis skemanya di `docs/modules/data-pipeline.md`. Skema harus tetap sama walau area diperluas.
3. **Perluas area pilot** secara terkontrol (parameter bbox, ukuran data dibatasi agar bisa dijalankan di laptop biasa). Pertahankan keluaran lama selama G1-A3 belum bermigrasi.
4. **Kategori tempat** yang wajib ada: SPBU, Indomaret, Alfamart, rumah sakit, puskesmas, sekolah, masjid, pasar, bank/ATM, kantor pemerintahan, terminal/stasiun/halte. Atribut jalan: kelas, lebar, jumlah lajur, arah, kecepatan. Bangunan: tinggi/jumlah lantai, fungsi, jejak denah. **Tutupan lahan** (sawah, kebun, taman, hutan) untuk bertani nanti.
5. **Privasi**: buang tag yang bisa mengenali individu (misalnya nama pemilik pada bangunan hunian). Hanya nama usaha dan fasilitas publik yang dipertahankan. Alamat hanya sampai tingkat jalan atau blok.
6. **Kualitas data**: laporan otomatis (jumlah fitur per kategori, anomali, bangunan tanpa tinggi, jalan terputus). Tandai nilai yang berasal dari perkiraan.
7. **Etika sumber**: hormati batas permintaan Overpass, simpan hasil unduhan (cache), catat lisensi dan atribusi.
8. Skrip bisa dijalankan ulang dan deterministik. Uji otomatis dengan data contoh kecil yang ikut di repo.

## Di luar lingkup
Pemuatan ke Godot (G1-A3), data negara lain.

## Selesai bila
Satu perintah menghasilkan paket chunk untuk area pilot sesuai skema, uji lulus, laporan kualitas ada, filter privasi teruji.
