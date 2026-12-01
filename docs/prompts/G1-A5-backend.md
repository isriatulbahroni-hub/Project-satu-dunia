# G1-A5: Backend dan server dunia bersama

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 2**, setelah PR G1-A1 di-merge.

## Tujuan
Landasan server untuk satu dunia bersama: akun, sesi, data pemain, dan fondasi ekonomi, yang bisa dipanggil klien Godot.

## Tugas
1. **Rancang server dunia** sesuai ADR G1-A1: server otoritatif (usulan: Godot headless dari proyek yang sama), pembagian wilayah/sel dunia, siapa berwenang atas apa, ruang lingkup minat (pemain hanya menerima data di sekitarnya), penyimpanan keadaan dunia. Tulis di `docs/modules/backend.md`.
2. **Akun dan sesi**: pendaftaran, login, token, pemulihan. Usulkan jumlah karakter per akun dan jelaskan alasannya.
3. **Data pemain**: profil, posisi terakhir, inventaris, uang. Semua perubahan uang lewat **buku besar (ledger)** yang tidak bisa diubah klien, dengan uji.
4. **Skema properti**: tanah (persil), bangunan, kepemilikan, riwayat. Hubungkan ke ID tempat dari paket data G1-A2. Disiapkan untuk gelombang 3.
5. **Klien jaringan** di `godot/modules/network/`: koneksi, otentikasi, sinkron posisi pemain dasar. Pilih protokol yang jalan di web dan HP (WebSocket/WebRTC/ENet) dan jelaskan.
6. **Keamanan**: validasi di server, batas laju, aturan akses (RLS), tidak ada rahasia di repo (`.env.example` saja).
7. **Data pribadi**: simpan seminimal mungkin, tulis daftar data yang disimpan dan alasannya, jangan merekam lokasi pemain di luar kebutuhan game.
8. **Uji**: uji skema/fungsi database (misalnya pgTAP) dan uji handshake jaringan bila bisa. Tulis perintah lokalnya. Nyatakan jujur yang belum bisa dijalankan.

## Di luar lingkup
Logika ekonomi lanjutan (gelombang 3), pemilihan dan jabatan (gelombang 4), fisika.

## Selesai bila
Skema dan fungsi inti punya uji (atau jelas ditandai belum dijalankan beserta alasannya), kontrak API dan protokol terdokumentasi, rancangan server dunia tertulis.
