# Nusantara — Simulasi Dunia Hidup

Dunia bersama (multiplayer) yang dikejar sedekat mungkin dengan dunia nyata. Dimulai dari Indonesia, lalu diperluas bertahap ke negara lain.

Pemain bisa berjalan dan berkendara di jalan aspal sungguhan, mampir ke SPBU, Indomaret, Alfamart, dan rumah sakit, membeli tanah dan rumah, membangun, bertani, bekerja sebagai pegawai, menjabat sampai gubernur, membuat paspor, lalu melancong ke negara lain. Cuaca dan kejadian alam mengikuti Indonesia: hujan, panas, banjir, gempa.

> **Untuk Claude pelaksana:** baca [CLAUDE.md](CLAUDE.md) dulu. Di sana ada tabel 'Kamu Claude N' yang menunjuk tugasmu.

## Arah

- **Engine: Godot 4.7.2 (GDScript)** untuk laptop dan HP. Ringan, gratis, dan filenya berbentuk teks sehingga mudah dikerjakan banyak Claude lewat GitHub.
- **Satu dunia bersama**, bukan banyak dunia terpisah.
- **Dunia dari data peta nyata** (OpenStreetMap): jalan, bangunan, dan tempat penting mengikuti Indonesia sungguhan.
- **Dibangun bertahap** dalam gelombang. Gelombang berikutnya baru ditulis setelah gelombang sebelumnya selesai dan ditinjau.
- **Tampilan:** dikejar sedekat mungkin dengan nyata. Dengan Godot di laptop dan HP biasa, kualitas setingkat GTA 6 tidak akan tercapai. Yang bisa dicapai: pencahayaan dan cuaca tropis yang meyakinkan, detail lokal Indonesia (warung, angkot, motor, kabel listrik), dan aset 3D yang bagus. **Aset 3D adalah penentu utama** dan tidak dibuat oleh Claude; harus dari Blender atau sumber aset lain.

## Status saat ini: prototipe awal

Sudah ada (satu pemain, area Sarinah–Thamrin, Jakarta Pusat):
- Jalan, footprint bangunan, dan lokasi usaha dari data OpenStreetMap.
- Cuaca Jakarta langsung dari Open-Meteo (dengan cache), hujan, serta posisi matahari dan bulan sesuai jam Jakarta.
- Peta mini, info tempat terdekat, kontrol sentuh untuk HP, penyimpanan posisi di perangkat.
- Renderer Compatibility (dipilih agar jalan di grafis terintegrasi). Karakter dan bangunan masih berbentuk sederhana.

Belum ada: server dan pemain lain, kendaraan yang bisa dikemudikan, uang dan pekerjaan, tanah dan rumah, bertani, jabatan, paspor, bencana.

**Catatan:** README versi lama menyebut pesanan kurir, saldo, dan rasa lapar, dan ada file uji `godot/tests/test_gameplay_features.gd`, tetapi fitur itu tidak terlihat di `godot/scripts/main.gd`. Hal ini ditinjau oleh G1-A1.

## Rancangan

| Lapisan | Rencana |
|---|---|
| Klien | Godot 4.7.2, laptop dan HP (web/Android), profil kualitas bertingkat |
| Dunia | Data OSM dipecah per potongan (chunk) dan dimuat sesuai posisi pemain |
| Server | Satu server otoritatif menentukan keadaan dunia (waktu, cuaca, kepemilikan, uang); klien hanya menampilkan. Rincian ditetapkan G1-A1 lewat ADR |
| Database | Akun, uang (buku besar yang tidak bisa diubah klien), tanah, rumah, jabatan |
| Cuaca | Waktu dan cuaca sinkron untuk semua pemain di wilayah yang sama; mode data nyata (Open-Meteo, BMKG bila syaratnya mengizinkan) dan mode simulasi |

## Roadmap

| Gelombang | Fokus | Isi ringkas | Status |
|---|---|---|---|
| G1 | Fondasi | Merapikan kode prototipe menjadi modul, pipeline data per chunk, dunia, kendaraan, backend dunia bersama, cuaca dan waktu, karakter dan NPC, UI dan aset | Tugas siap, belum dikerjakan |
| G2 | Pilot bisa dimainkan | Area pilot diperluas, jalan kaki dan mengemudi, SPBU/minimarket berfungsi, cuaca dari server, login, dua pemain saling melihat | Belum |
| G3 | Ekonomi dan properti | Uang, kerja, beli tanah dan rumah, membangun, bertani | Belum |
| G4 | Masyarakat | Jabatan, pemilihan sampai gubernur, peraturan wilayah, layanan publik | Belum |
| G5 | Dunia luar | Paspor, imigrasi, bandara, negara kedua | Belum |
| G6 | Perluasan | Indonesia penuh, rilis HP, tambah negara satu per satu | Belum |

Rincian dan ide masa depan ada di [docs/ROADMAP.md](docs/ROADMAP.md).

## Privasi dan batas

- Rumah dan bangunan mengikuti bentuk dari data peta, tetapi **penghuni dan pemilik bersifat fiktif** (NPC atau kosong sampai dibeli pemain). Data pribadi warga tidak dipakai.
- Jual-beli di dalam game hanya memindahkan kepemilikan di dalam game, bukan hak atas properti asli.
- Game **tidak melacak orang atau kendaraan pribadi**. Orang dan lalu lintas bersifat simulasi yang mengikuti pola nyata. Posisi asli hanya untuk data publik yang memang terbuka (misalnya transportasi umum, pesawat, kapal) bila sumbernya tersedia dan syaratnya mengizinkan.
- Ada rencana jalur permintaan hapus atau sensor bagi warga yang tidak ingin bangunannya tampil rinci.
- Periksa syarat lisensi data dan aturan perlindungan data pribadi (UU PDP) sebelum rilis publik.

## Menjalankan prototipe

1. Buka Godot 4.7.2.
2. Pilih **Import** atau **Scan**, lalu pilih `godot/project.godot`.
3. Jalankan dengan **F5** (atau **F6** untuk scene yang terbuka).

Kontrol: `W A S D` / tombol panah untuk berjalan, `Shift` berlari, `E` info tempat OSM terdekat, `T` perbarui cuaca langsung. Di HP: joystick, tombol LARI dan INFO. Peta mini bisa diperbesar dengan mengetuknya.

Memperbarui potongan peta (butuh internet):

```powershell
python tools\import_osm.py --bbox 106.8175,-6.1925,106.8285,-6.1815 --output godot\data\central_jakarta_map.json
```

Uji konektivitas rute OSM:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/test_osm_navigation.gd
```

Preview browser versi lama (Three.js) masih ada di `index.html`: jalankan `python -m http.server 4187` lalu buka `http://localhost:4187`. Versi ini membutuhkan internet untuk memuat Three.js.

## Dokumen

| Dokumen | Isi |
|---|---|
| [CLAUDE.md](CLAUDE.md) | Pintu masuk untuk 8 Claude pelaksana |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Gelombang, urutan, dan ide masa depan |
| [docs/prompts/G1-ATURAN.md](docs/prompts/G1-ATURAN.md) | Aturan bersama gelombang 1 |
| [docs/prompts/](docs/prompts/) | Tugas G1-A1 sampai G1-A8 |
| [docs/CONTRACT_CHANGES.md](docs/CONTRACT_CHANGES.md) | Usulan perubahan kontrak antar modul |

## Atribusi data

© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Data OSM dan basis data turunan tunduk pada [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Cuaca: Open-Meteo. Atribusi ini wajib tampil di dalam game.
