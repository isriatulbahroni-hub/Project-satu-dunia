# Arsitektur

Status: awal (G1-A1, 2 Des 2026). Diperbarui setiap modul menambah kontraknya.

## Peta komponen

```
Data peta OSM --(G1-A2)--> paket chunk --(G1-A3)--> Dunia (klien Godot)
                                                   ^  ^  ^  ^
                                  Kendaraan (A4) --+  |  |  +-- UI (A8)
                                  Karakter/NPC (A7) --+  +----- Cuaca/waktu (A6)
                                                   |
Klien Godot <--WebSocket--> Server dunia otoritatif (A5) <--> Database Postgres (A5)
```

Alur: data peta diproses jadi chunk, klien memuat chunk di sekitar pemain, server menentukan keadaan bersama (waktu, cuaca, kepemilikan, uang), klien menampilkan dan mengirim niat pemain. Rincian keputusan ada di `docs/adr/`.

## Struktur folder
Lihat ADR 0002.

## Kontrak antar modul
'Ada' berarti sudah ada di kode prototipe (diperiksa dari bacaan kode, belum dijalankan). 'Rencana' berarti harus dibuat pemilik modul.

| Modul | Menyediakan | Dipakai oleh | Status |
|---|---|---|---|
| Dunia (`OSMCity`) | `find_nearest_place(pos, max_dist) -> Dictionary`, `get_place_world_position(place) -> Vector3`, `find_route(start, dest) -> PackedVector3Array`, `road_graph` (AStar3D), properti `roads`, `buildings`, `places`, `map_bounds`, `player_spawn_position`, sinyal `map_data_ready` | UI, Karakter, Kendaraan | Ada |
| Dunia | `get_ground_height(pos)`, `get_surface_type(pos)` (aspal/trotoar/tanah), API chunk | Kendaraan, Karakter | Rencana (G1-A3) |
| Cuaca/waktu | Nilai di `main.gd`: `weather_index`, `weather_condition`, `weather_temperature`, `weather_source` | UI | Ada |
| Cuaca/waktu | Sinyal `EventBus.weather_changed`, `world_time_changed`; `get_surface_condition(pos)` (kering/basah/tergenang) | UI, Kendaraan, NPC | Rencana (G1-A6) |
| Karakter | `player: CharacterBody3D` di `main.gd` | Kamera, UI | Ada |
| Karakter | Sinyal `EventBus.player_spawned`, antarmuka naik/turun kendaraan | Kendaraan, UI | Rencana (G1-A7) |
| UI | `OSMMinimap`: `configure(...)`, `update_state(pos)`, `set_map_expanded(bool)`, sinyal `activated` | `main.gd` | Ada |
| UI | Aksi InputMap bersama laptop dan HP | Kendaraan, Karakter | Rencana (G1-A8) |
| Kendaraan | Spesifikasi berbasis data, `enter/exit`, bahan bakar, antarmuka SPBU | Dunia (SPBU), UI | Rencana (G1-A4) |
| Jaringan/server | Autentikasi, sinkron posisi, kejadian dunia | Semua | Rencana (G1-A5) |

Sinyal global yang sudah disiapkan di `core/event_bus.gd`: `world_time_changed`, `weather_changed`, `player_spawned`, `place_interacted`, `module_ready`. Menambah sinyal = usulan di `docs/CONTRACT_CHANGES.md`.

## Aturan penting
- Modul tidak memanggil internal modul lain; lewat antarmuka tertulis atau `EventBus`.
- Klien tidak menentukan uang, kepemilikan, atau waktu dunia; server yang menentukan.
- Tidak ada panggilan jaringan ke layanan eksternal dari modul render (dunia, kendaraan, karakter). Data eksternal lewat pipeline atau server.
- Privasi: lihat `docs/prompts/G1-ATURAN.md` dan ROADMAP.
