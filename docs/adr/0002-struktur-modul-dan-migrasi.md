# ADR 0002: Struktur modul dan migrasi prototipe

Status: diusulkan (dianggap disetujui bila Ron me-merge PR ini)
Penulis: G1-A1, 2 Des 2026

## Konteks
Rencana awal: G1-A1 memecah `main.gd` dan memindahkan semua kode prototipe ke modul sebelum agen lain mulai. G1-A1 tidak bisa menjalankan Godot, sedangkan uji yang ada terikat ke internal `main.gd`. Memecah sekitar 80 KB kode secara buta berisiko merusak prototipe tanpa ada yang tahu.

## Keputusan

### Struktur
```
godot/
  core/        bus sinyal, pemuat modul, tipe bersama   (G1-A1)
  modules/
    world/ vehicles/ weather/ characters/ ui/ network/
  data/        paket data peta                            (G1-A2)
  tests/       uji; uji modul di tests/<modul>/
  scripts/     kode prototipe lama (dimigrasikan bertahap)
```

### Pemuatan modul
- `core/event_bus.gd` (autoload `EventBus`): sinyal antar modul.
- `core/module_host.gd` (autoload `ModuleHost`): memuat modul yang tercantum di `core/module_registry.gd` setelah scene utama siap.
- `module_registry.gd` berisi satu baris komentar per modul. **Pemilik modul mengaktifkan barisnya sendiri** (hapus tanda `#`). Satu baris per modul agar tidak ada konflik penggabungan.
- Selama registri kosong, `ModuleHost` tidak melakukan apa pun, jadi prototipe tidak berubah.

### Migrasi kode prototipe: bertahap oleh pemilik modul
Pemilik modul memindahkan bagiannya sendiri saat modulnya dikerjakan, memakai `git mv` (bukan mengetik ulang) dan, bila mungkin, memisahkan commit pemindahan dari commit perubahan isi.

| Bagian prototipe | Tujuan | Pemilik | Langkah |
|---|---|---|---|
| Cuaca live/cache, matahari dan bulan, hujan, langit dan lingkungan (di `main.gd`) | `modules/weather/` | G1-A6 | 2 |
| `osm_city.gd` (muat data, mesh, graf jalan, penanda). Unduhan Overpass dihapus | `modules/world/` | G1-A3 | 3 |
| Pemain, kamera, gerak (di `main.gd`) | `modules/characters/` | G1-A7 | 4 |
| HUD, kontrol sentuh, notifikasi (di `main.gd`), `osm_minimap*.gd` | `modules/ui/` | G1-A8 | 4, setelah PR G1-A7 di-merge |
| Simpan/muat posisi | `core/` atau modul pemain | G1-A7 bersama G1-A5 | 4 |

Aturan:
- `main.gd` tetap milik G1-A1, tetapi **pada satu waktu hanya satu agen** yang menyunting `main.gd` (urutan di tabel). Agen berikutnya menunggu PR agen sebelumnya di-merge.
- Pemindah wajib memperbarui uji yang terdampak dalam PR yang sama (pindahkan ke `tests/<modul>/`), tanpa mengurangi cakupan. `test_gameplay_features.gd` memuat uji minimap, kontrol sentuh, cuaca, matahari/bulan, dan gerak pemain; pecah sesuai pemilik.
- Perilaku tidak boleh berubah dalam PR pemindahan. Perubahan fitur di PR terpisah.
- Pemindah menyatakan jujur bila tidak bisa menjalankan Godot.

## Konsekuensi
- Risiko merusak prototipe diperkecil, tetapi `main.gd` tetap besar sampai langkah 4.
- G1-A6 dan G1-A3 mengerjakan bagian prototipe yang menyentuh mereka tanpa menunggu G1-A1 memecah semuanya.
