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

## Ide masa depan (belum dijadwalkan)

- **Posisi nyata kendaraan umum, pesawat, dan kapal** bila sumber datanya tersedia dan syaratnya mengizinkan. Kandidat gelombang 3 atau 4.
- **Lalu lintas dan keramaian yang mengikuti pola nyata** (misalnya macet pagi, sepi tengah malam, ramai saat hujan) memakai data agregat, bukan pelacakan individu.
- **Tidak akan dibuat:** pelacakan orang atau kendaraan pribadi tertentu.
- **Rumah warga:** bentuk dari data peta, penghuni fiktif. Jalur permintaan hapus atau sensor bagi warga. Fitur beli dan sewa masuk G3.
- **Mode bencana nyata:** gempa dan cuaca dari data BMKG sebagai mode pilihan (setelah syarat penggunaan datanya diperiksa), di samping mode simulasi.
