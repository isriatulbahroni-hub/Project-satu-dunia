extends Node
## Bus sinyal global antar modul (autoload 'EventBus').
## Modul memancarkan dan mendengarkan sinyal di sini, bukan memanggil internal modul lain.
## Menambah sinyal baru = usulan kontrak di docs/CONTRACT_CHANGES.md.

## Waktu dunia berubah (dipancarkan modul waktu atau klien jaringan).
signal world_time_changed(unix_time: float)
## Cuaca berubah. precipitation_level: 0 tidak hujan, 1 hujan ringan, 2 hujan lebat.
signal weather_changed(condition: String, precipitation_level: int)
## Pemain lokal siap dikendalikan.
signal player_spawned(player: Node3D)
## Pemain berinteraksi dengan sebuah tempat (data tempat dari modul dunia).
signal place_interacted(place: Dictionary)
## Sebuah modul selesai dimuat oleh ModuleHost.
signal module_ready(module_name: String)
