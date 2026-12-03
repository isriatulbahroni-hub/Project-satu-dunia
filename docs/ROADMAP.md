# Roadmap Nusantara

Setiap gelombang harus menghasilkan sesuatu yang bisa dijalankan dan ditinjau. Gelombang berikutnya baru dirinci setelah gelombang sebelumnya selesai.

## Gelombang

| Gelombang | Fokus | Isi | Kriteria selesai |
|---|---|---|---|
| G1 | Fondasi | 8 Claude, dikerjakan berurutan dalam 4 langkah (lihat CLAUDE.md): prototipe dipecah menjadi modul, arsitektur dan ADR, data peta per chunk, dunia, kendaraan, backend dan server dunia bersama, cuaca dan waktu, karakter dan NPC, UI dan aset | Tiap modul terdokumentasi, kontrak antar modul tertulis, uji otomatis yang bisa dijalankan lulus, yang belum teruji ditandai jujur, prototipe tetap bisa dijalankan |
| G2 | Pilot bisa dimainkan | Area pilot (mulai dari Sarinah–Thamrin, Jakarta Pusat, lalu diperluas), jalan kaki dan mengemudi, SPBU dan minimarket berfungsi, cuaca dari server, login, dua pemain saling melihat, jalan di laptop dan HP | Dua pemain di satu dunia bisa berjalan, mengemudi, dan melihat cuaca yang sama |
| G3 | Ekonomi dan properti | Uang, pekerjaan, beli tanah dan rumah, membangun, bertani | Pemain membeli tanah, membangun atau membeli rumah, bekerja, dan saldo tersimpan di server |
| G4 | Masyarakat | Jabatan dan pemilihan (sampai gubernur), peraturan wilayah, layanan publik (rumah sakit, polisi, dan lain-lain) | Satu wilayah punya pemilihan yang berjalan dan jabatan yang punya wewenang nyata |
| G5 | Dunia luar | Paspor, imigrasi, bandara, negara kedua | Pemain membuat paspor dan terbang ke negara kedua |
| G6 | Perluasan | Indonesia penuh, rilis HP, tambah negara satu per satu | Beta publik |

G2 sampai G6 hanya kerangka. Kriteria rinci ditulis saat gelombang itu dimulai. Ukuran data dan biaya server memengaruhi G6.

## Rincian tahap berikutnya (diperbarui 3 Des 2026)

Urutan pengembangan yang disepakati: jangan membuat seluruh Indonesia lebih dulu; bangun satu kawasan yang benar-benar berfungsi. Daftar ini melengkapi tabel gelombang di atas; tiap butir dikerjakan Claude lain saat gelombangnya dimulai.

**Tahap 1, Fondasi (G1), sisa pekerjaan**
- Sudah: kualitas bangunan dan performanya (G1-A3 sebagian, lihat `docs/status/G1-A3.md`).
- Belum: pindahkan `osm_city.gd`, pemuatan chunk bertahap, jalan (marka, trotoar, penyeberangan), tempat penting bertipe, lahan, tanah tidak datar, dukungan multipolygon OSM di pipeline, data tempat penting (rumah sakit, puskesmas, sekolah, masjid, pasar, bank, ATM, kantor pemerintahan, transportasi umum), kualitas visual lanjutan (aset pengganti prosedural).
- Belum: preset ekspor Android dan PWA (G1-A8), pengaturan grafis rendah/sedang/tinggi dan optimasi HP kelas bawah, sambungan `set_night_amount` ke waktu.

**Tahap 2, Dunia multiplayer (G2)**: login dan profil (migrasi Supabase belum pernah dijalankan: jalankan dan uji), server otoritatif, pemain saling melihat, sinkronisasi posisi, chat, penyimpanan token login di perangkat, pemulihan saat koneksi putus. Tambahan yang belum terjadwal: **anti-cheat dasar, moderasi (lapor dan blokir), backup database, pemantauan server** harus ada sebelum uang masuk di G3.

**Tahap 3, Kendaraan dan NPC (G2-G3)**: mengemudi (modul G1-A4), lalu lintas, warga berjalan, bekerja dan pulang, transportasi umum, SIM dan bengkel.

**Tahap 4, Kehidupan ekonomi (G3)**: uang, pekerjaan, toko, properti (skema kepemilikan tanah dan rumah belum ada), pertanian, perdagangan, sistem transaksi aman, notifikasi, admin panel.

**Tahap 5, Pemerintahan dan sosial (G4)**: jabatan, pemilihan, keluarga, komunitas, layanan publik.

**Tahap 6, Perluasan dunia (G5-G6)**: Indonesia lebih luas, lalu Malaysia dan negara lain; paspor, bandara, imigrasi.

## Ide masa depan (belum dijadwalkan)

- **Posisi nyata kendaraan umum, pesawat, dan kapal** bila sumber datanya tersedia dan syaratnya mengizinkan. Kandidat gelombang 3 atau 4.
- **Lalu lintas dan keramaian yang mengikuti pola nyata** (misalnya macet pagi, sepi tengah malam, ramai saat hujan) memakai data agregat, bukan pelacakan individu.
- **Tidak akan dibuat:** pelacakan orang atau kendaraan pribadi tertentu.
- **Rumah warga:** bentuk dari data peta, penghuni fiktif. Jalur permintaan hapus atau sensor bagi warga. Fitur beli dan sewa masuk G3.
- **Mode bencana nyata:** gempa dan cuaca dari data BMKG sebagai mode pilihan (setelah syarat penggunaan datanya diperiksa), di samping mode simulasi.
