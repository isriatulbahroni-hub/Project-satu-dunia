# G1-A6: Cuaca, waktu, dan bencana

Baca dulu `docs/prompts/G1-ATURAN.md`. Mulai di **langkah 2**, setelah PR G1-A1 di-merge. Pada langkah 2 **hanya kamu** yang menyunting `godot/scripts/main.gd`.

## Tujuan
Membuat modul `godot/modules/weather/`: waktu dunia, cuaca, dan kejadian alam yang mengikuti Indonesia, sama untuk semua pemain di wilayah yang sama.

## Tugas
0. **Migrasi lebih dulu.** Pindahkan bagian cuaca dari `main.gd` ke `godot/modules/weather/`: cuaca live dan cache (Open-Meteo), `_solar_position`, `_moon_position`, `_update_solar_lighting`, hujan (`_build_rain`), langit dan lingkungan (`_create_environment`, shader `jakarta_sky`), jam dan label status cuaca. Gunakan `git mv` untuk file dan pindahkan fungsi tanpa mengubah isinya. **Perilaku harus sama.** `test_gameplay_features.gd` menguji cuaca, matahari, bulan, dan jam lewat internal `main.gd`: pindahkan bagian itu ke `godot/tests/weather/` dan perbarui, sementara bagian uji minimap, sentuh, dan gerak pemain dibiarkan untuk pemiliknya. Pakai PR terpisah untuk pemindahan murni. Aktifkan baris modulmu di `core/module_registry.gd` bila dipakai.
1. **Tidak hardcode Jakarta**: lintang, bujur, dan zona waktu (WIB/WITA/WIT) menjadi parameter wilayah.
2. **Waktu dunia**: jam game dan kalender, kecepatan waktu yang bisa diatur. Sumber kebenaran ada di server; klien hanya menampilkan. Tulis kontraknya untuk G1-A5 (sinyal `EventBus.world_time_changed`).
3. **Cuaca**: cerah, berawan, mendung, gerimis, hujan, badai petir, kabut, dengan transisi halus dan efek ke dunia (basah, genangan, suara). Antarmuka kondisi permukaan untuk modul kendaraan dan dunia. Sinyal `EventBus.weather_changed`.
4. **Kejadian alam**: banjir, gempa (guncangan, peringatan), angin kencang, dengan skema (jenis, wilayah, kekuatan, durasi) yang dipicu server. Sediakan **mode simulasi** dengan frekuensi yang bisa diatur.
5. **Data nyata**: riset penyambungan opsional ke BMKG untuk cuaca dan gempa. **Periksa dan catat syarat penggunaannya; jangan mengasumsikan.** Periksa juga syarat pemakaian Open-Meteo. Dalam dunia bersama, cuaca diambil server, bukan tiap klien.
6. **Uji**: perhitungan matahari/bulan dan model cuaca sebagai fungsi murni, diuji dengan nilai yang bisa diverifikasi (jelaskan sumber acuannya).
7. Daftar kebutuhan aset (partikel hujan, suara, tekstur basah, efek).

## Di luar lingkup
Penyiaran kejadian lewat jaringan (G1-A5 lewat kontrak), dampak ekonomi bencana.

## Selesai bila
Perilaku prototipe terjaga setelah dipindah, fungsi murni punya uji, kontrak dengan server dan modul lain tertulis, kode visual yang belum dijalankan ditandai, kebutuhan aset terdaftar.
