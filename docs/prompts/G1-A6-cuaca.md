# G1-A6: Cuaca, waktu, dan bencana

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 2**, setelah PR G1-A1 di-merge (kode cuaca prototipe akan sudah dipindah ke `godot/modules/weather/`).

## Tujuan
Menyempurnakan modul `godot/modules/weather/`: waktu dunia, cuaca, dan kejadian alam yang mengikuti Indonesia, sama untuk semua pemain di wilayah yang sama.

## Tugas
1. **Mulai dari kode yang ada**: cuaca Jakarta dari Open-Meteo (dengan cache), posisi matahari dan bulan dari jam Jakarta, hujan, langit (shader). Pertahankan perilakunya.
2. **Tidak hardcode Jakarta**: lintang, bujur, dan zona waktu (WIB/WITA/WIT) menjadi parameter wilayah, supaya bisa dipakai di seluruh Indonesia.
3. **Waktu dunia**: jam game dan kalender, kecepatan waktu yang bisa diatur. Sumber kebenaran ada di server; klien hanya menampilkan. Tulis kontraknya untuk G1-A5.
4. **Cuaca**: cerah, berawan, mendung, gerimis, hujan, badai petir, kabut, dengan transisi halus dan efek ke dunia (basah, genangan, suara). Antarmuka kondisi permukaan untuk modul kendaraan dan dunia.
5. **Kejadian alam**: banjir, gempa (guncangan, peringatan), angin kencang, dengan skema (jenis, wilayah, kekuatan, durasi) yang dipicu server. Sediakan **mode simulasi** dengan frekuensi yang bisa diatur, karena yang realistis belum tentu menyenangkan.
6. **Data nyata**: riset penyambungan opsional ke BMKG untuk cuaca dan gempa. **Periksa dan catat syarat penggunaannya; jangan mengasumsikan.** Open-Meteo tetap sebagai cadangan.
7. **Uji**: pisahkan perhitungan matahari/bulan dan model cuaca sebagai fungsi murni dan uji dengan nilai yang bisa diverifikasi (jelaskan sumber nilai acuannya).
8. Daftar kebutuhan aset (partikel hujan, suara, tekstur basah, efek).

## Di luar lingkup
Penyiaran kejadian lewat jaringan (G1-A5 lewat kontrak), dampak ekonomi bencana (gelombang berikutnya).

## Selesai bila
Fungsi murni punya uji lulus, perilaku prototipe terjaga, kontrak dengan server dan modul lain tertulis, kode visual yang belum dijalankan ditandai, kebutuhan aset terdaftar.
