# G1-A7: Karakter, NPC, dan lalu lintas

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 4**, setelah modul dunia dan kendaraan di-merge. Kamu menyunting `main.gd` **sebelum** G1-A8.

## Tujuan
Modul `godot/modules/characters/`: karakter pemain yang bergerak baik, NPC yang hidup, dan lalu lintas yang membuat dunia terasa ramai, tanpa melacak orang sungguhan.

## Tugas
0. **Migrasi lebih dulu.** Pindahkan pemain, kamera, dan gerak dari `main.gd` (`_build_player`, gerak di `_physics_process`, kamera di `_process`, animasi kaki) ke `godot/modules/characters/`, tanpa mengubah perilaku. Pindahkan dan perbarui uji gerak pemain dari `test_gameplay_features.gd` ke `godot/tests/characters/`. Pancarkan `EventBus.player_spawned`. Simpan/muat posisi (`_save_game`, `_load_game`) dibahas bersama G1-A5. PR terpisah untuk pemindahan murni. Catatan: prototipe saat ini tidak punya NPC atau lalu lintas (uji bahkan memastikan tidak ada agen buatan).
1. **Karakter pemain**: gerak (jalan, lari, jongkok, loncat), naik dan turun kendaraan, interaksi dengan tempat (antarmuka umum).
2. **Tampilan karakter**: siapkan agar model manusia (.glb) mudah dipasang menggantikan kapsul, dengan titik kait animasi. Rancang data kustomisasi (tubuh, wajah, pakaian).
3. **Animasi**: state machine (diam, jalan, lari, mengemudi, naik motor), kebutuhan rangka dan retarget.
4. **NPC pejalan kaki**: jadwal harian sederhana, rute di trotoar dan penyeberangan memakai graf jalan dari modul dunia, reaksi terhadap hujan dan kejadian alam. NPC bersifat simulasi mengikuti pola, bukan data orang nyata.
5. **Lalu lintas**: kendaraan NPC mengikuti jalur, aturan dasar (lajur, lampu lalu lintas, antre, memberi jalan). Tulis logika pengikut jalur sebagai kode murni yang bisa diuji.
6. **Kepadatan mengikuti pola**: parameter keramaian per jam dan cuaca.
7. **Skala dan performa**: jumlah NPC dan kendaraan dibatasi dan dikendalikan (jarak, LOD perilaku, pooling). Tulis anggaran target untuk laptop dan HP bersama G1-A8.
8. **Jaringan**: NPC disimulasikan di server dan dikirim ke klien di sekitar; usulkan di CONTRACT_CHANGES.md sesuai ADR 0001.
9. Daftar kebutuhan aset (rangka, animasi, model orang, pakaian).

## Di luar lingkup
Percakapan NPC berbasis AI, pekerjaan dan ekonomi NPC.

## Selesai bila
Perilaku pemain prototipe terjaga setelah dipindah; logika non-visual (jadwal, pengikut jalur, aturan lalu lintas) punya uji; antarmuka ke modul lain tertulis; kode yang belum dijalankan ditandai; kebutuhan aset terdaftar.
