# G1-A7: Karakter, NPC, dan lalu lintas

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 4**, setelah modul dunia dan kendaraan di-merge.

## Tujuan
Modul `godot/modules/characters/`: karakter pemain yang bergerak baik, NPC yang hidup, dan lalu lintas yang membuat dunia terasa ramai, tanpa melacak orang sungguhan.

## Tugas
1. **Karakter pemain**: mulai dari kode pemain prototipe (CharacterBody3D, kapsul sederhana) yang sudah dipindah G1-A1. Gerak (jalan, lari, jongkok, loncat), naik dan turun kendaraan, interaksi dengan tempat (antarmuka umum).
2. **Tampilan karakter**: siapkan agar model manusia (.glb) mudah dipasang menggantikan kapsul, dengan titik kait animasi. Rancang data kustomisasi (tubuh, wajah, pakaian).
3. **Animasi**: state machine (diam, jalan, lari, mengemudi, naik motor), kebutuhan rangka dan retarget.
4. **NPC pejalan kaki**: jadwal harian sederhana, rute di trotoar dan penyeberangan memakai graf jalan dari modul dunia, reaksi terhadap hujan dan kejadian alam (antarmuka ke modul cuaca). NPC bersifat simulasi mengikuti pola, bukan data orang nyata.
5. **Lalu lintas**: kendaraan NPC mengikuti jalur, aturan dasar (lajur, lampu lalu lintas, antre, memberi jalan). Tulis logika pengikut jalur sebagai kode murni yang bisa diuji. Bila prototipe sudah punya pejalan kaki/kendaraan di data OSM atau minimap, gunakan sebagai titik awal.
6. **Kepadatan mengikuti pola**: parameter keramaian per jam dan cuaca (ramai pagi, sepi tengah malam, lebih sepi saat hujan deras).
7. **Skala dan performa**: jumlah NPC dan kendaraan dibatasi dan dikendalikan (jarak, LOD perilaku, pooling). Tulis anggaran target untuk laptop dan HP bersama G1-A8.
8. **Jaringan**: NPC disimulasikan di server dan dikirim ke klien di sekitar; usulkan di CONTRACT_CHANGES.md sesuai ADR G1-A1.
9. Daftar kebutuhan aset (rangka, animasi, model orang, pakaian).

## Di luar lingkup
Percakapan NPC berbasis AI, pekerjaan dan ekonomi NPC.

## Selesai bila
Logika non-visual (jadwal, pengikut jalur, aturan lalu lintas) punya uji lulus; antarmuka ke modul lain tertulis; kode yang belum dijalankan ditandai; kebutuhan aset terdaftar.
