# ADR 0001: Engine, bahasa, dan arsitektur klien-server

Status: diusulkan (dianggap disetujui bila Ron me-merge PR ini)
Penulis: G1-A1, 2 Des 2026

## Konteks
Tujuan: dunia bersama yang tampak nyata, di laptop dan HP. Laptop Ron tidak mampu menjalankan Unreal Engine 5. Prototipe Godot 4.7.2 sudah ada. Banyak Claude bekerja paralel lewat GitHub.

## Keputusan

1. **Engine Godot 4.7.2, bahasa GDScript.** File proyek berbentuk teks (`.gd`, `.tscn`, `.tres`) sehingga bisa digabung di Git.
   Ditolak: Unreal Engine 5 (tidak mampu di laptop; file biner sulit digabung), Unity, serta Three.js/TypeScript (batas grafis; prototipe lama diarsipkan).
2. **Renderer dasar: Compatibility** untuk semua platform. Setahu saya ekspor web hanya mendukung renderer ini; G1-A8 memverifikasinya dan menilai opsi kualitas lebih tinggi untuk desktop bila ada anggaran performa terukur. Kualitas tampilan akan lebih ditentukan oleh aset dan pencahayaan daripada renderer.
3. **Server otoritatif.** Server adalah build Godot headless (preset `dedicated_server`) dari proyek yang sama; klien tidak dipercaya. Transport: **WebSocket** lewat `MultiplayerAPI` bawaan Godot, karena jalan di browser dan aplikasi native.
   Ditolak: ENet/UDP (tidak jalan di browser), WebRTC (lebih rumit untuk awal), layanan multiplayer pihak ketiga (biaya dan ketergantungan).
4. **Skala dunia.** Dunia dibagi per chunk. Server hanya mengirim data chunk di sekitar pemain (interest management). Satu proses server melayani sekelompok wilayah. Rincian di G1-A5.
5. **Data permanen** (akun, uang, tanah, rumah, jabatan) di Postgres (Supabase), diakses lewat server atau API, tidak langsung dari klien. Uang memakai buku besar yang hanya bisa ditambah (append-only).
6. **Data dunia hanya dari pipeline** (G1-A2) per chunk. Unduhan Overpass di klien dihapus (lihat temuan 3 di AUDIT).
7. **Koordinat.** Dunia memakai meter lokal per chunk dengan titik asal chunk, dan klien menggeser titik asal (floating origin) agar presisi float32 terjaga. Server menyimpan posisi sebagai lintang/bujur (double) atau koordinat meter dengan referensi chunk. Ukuran chunk ditetapkan G1-A2 (usulan 500 m). Konversi lintang/bujur ke meter ada di `godot/core/` (dibuat G1-A2/G1-A3 bersama kontraknya).
8. **Bahasa lain.** C# tidak dipakai (setahu saya ekspor web Godot 4 belum mendukung C#). GDExtension (C++/Rust) hanya untuk bagian performa kritis dan lewat ADR baru.
9. **Menampilkan hasil di Vercel.** Preset Web tanpa thread tidak butuh header khusus. Usulan: CI mengekspor build web ke branch `web-build` yang dipasang ke Vercel, sehingga `godot/build/web` bisa keluar dari Git. **Keputusan akhir ada pada Ron**; sampai saat itu `godot/build/web` dibiarkan.
10. **Prototipe Three.js lama** (`index.html` di root) diarsipkan dan tidak dikembangkan. Penghapusannya menunggu persetujuan Ron.

## Konsekuensi
- Tampilan setingkat GTA 6 tidak tercapai; target: pencahayaan dan cuaca tropis yang meyakinkan, detail lokal, dan aset 3D bagus. Aset 3D dibuat manusia (Blender, sumber lain), bukan Claude.
- Claude umumnya tidak bisa menjalankan Godot, jadi hasil harus diverifikasi Ron atau CI.
- Server otoritatif menambah kerja di awal, tetapi menjadi syarat ekonomi dan properti yang tidak bisa dicurangi.
