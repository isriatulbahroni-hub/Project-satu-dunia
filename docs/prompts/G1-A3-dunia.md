# G1-A3: Dunia

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 3**, setelah data chunk dari G1-A2 dan perapihan dari G1-A1 di-merge.

## Tujuan
Modul `godot/modules/world/` yang membangun dunia dari data chunk dan memuat serta membuangnya sesuai posisi pemain, dengan tampilan yang jauh lebih meyakinkan daripada kotak sederhana.

## Tugas
1. **Streaming chunk**: muat dan buang chunk di sekitar pemain, tanpa hentakan frame (bangun di thread atau dicicil per frame). Pakai format dari `docs/modules/data-pipeline.md`.
2. **Jalan**: mesh jalan dari garis, lebar dan lajur dari atribut, marka dasar, trotoar, persimpangan, penyeberangan. Jaringan jalan (graf) dibuka sebagai antarmuka untuk NPC dan lalu lintas (prototipe sudah punya rute jalan; pertahankan fungsinya).
3. **Bangunan**: ekstrusi dari jejak denah sesuai tinggi, atap, variasi bentuk berdasarkan fungsi, ciri khas Indonesia (atap, pagar, warung depan rumah) sebagai parameter variasi.
4. **Tempat penting** (SPBU, Indomaret, Alfamart, rumah sakit, dan seterusnya): objek bertipe dengan titik interaksi, siap diganti aset 3D. Antarmuka: cari tempat terdekat, ambil info.
5. **Lahan**: sawah, kebun, taman dari tutupan lahan, sebagai jenis lahan yang nanti bisa diolah.
6. **Performa**: MultiMesh/instancing, batas jarak, LOD sederhana, tabrakan hanya di dekat pemain. Anggaran untuk laptop dan HP (koordinasikan angka dengan G1-A8).
7. **Antarmuka untuk modul lain**: tinggi permukaan, jenis permukaan (aspal/trotoar/tanah), tempat terdekat, graf jalan. Tulis di `docs/modules/world.md`.
8. Pertahankan dan pindahkan uji OSM yang ada (`godot/tests/world/`).
9. Daftar kebutuhan aset (modul bangunan, rambu, tiang listrik, pohon, tekstur aspal) di `docs/modules/world.md`.

## Di luar lingkup
Cuaca, kendaraan, karakter, UI, interior bangunan, jual-beli properti.

## Selesai bila
Chunk dimuat dan dibuang dengan benar (diuji sejauh bisa tanpa tampilan), logika geometri punya uji, antarmuka terdokumentasi, kode yang belum dijalankan ditandai, kebutuhan aset terdaftar.
