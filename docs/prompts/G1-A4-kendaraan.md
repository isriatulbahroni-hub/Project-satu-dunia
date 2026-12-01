# G1-A4: Kendaraan

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 3**.

## Tujuan
Modul `godot/modules/vehicles/`: mobil dan motor yang bisa dikemudikan dan terasa nyata, di laptop dan HP, siap dipakai di dunia bersama.

## Tugas
1. **Fisika**: pilih dan jelaskan pendekatan (VehicleBody3D bawaan Godot atau kendali sendiri berbasis raycast). Mesin, transmisi, suspensi, ban, rem, traksi di aspal kering dan basah.
2. **Kelas kendaraan** berbasis data (bukan hardcode): mobil penumpang, pikap, angkot, bus, truk, motor.
3. **Naik dan turun** kendaraan, kamera orang ketiga dan dalam kendaraan.
4. **Bahan bakar**: konsumsi, tangki, antarmuka untuk SPBU (isi, harga dari server). Mogok bila habis.
5. **Kerusakan dan perawatan** dasar sebagai data dan logika.
6. **Kendali**: papan ketik/gamepad (laptop) dan sentuh/miring (HP), lewat InputMap yang disepakati dengan G1-A8.
7. **Cuaca**: antarmuka menerima kondisi permukaan (kering/basah/banjir) dari modul cuaca dan jenis permukaan dari modul dunia; sebelum final, pakai stub.
8. **Jaringan**: rancang agar kendaraan bisa direplikasi (posisi, kecepatan, kemudi) di dunia bersama sesuai ADR G1-A1; usulkan di CONTRACT_CHANGES.md bila perlu.
9. **Mobil Chiron** (dibuat di Blender): tulis persyaratan impor (format .glb, skala, pivot, nama tulang/roda, LOD) di `docs/modules/vehicle.md`.
10. Daftar kebutuhan aset (model, suara mesin, ban, efek asap/debu).

## Di luar lingkup
Pembelian kendaraan dan ekonomi (gelombang 3), lalu lintas NPC (G1-A7).

## Selesai bila
Logika non-visual (konsumsi bensin, tabel kelas kendaraan) punya uji lulus; kode fisika dan kendali terdokumentasi dan ditandai belum dijalankan bila memang belum; kebutuhan aset terdaftar.
