extends Node
## Titik masuk modul kendaraan (G1-A4).
## Barisnya di core/module_registry.gd sengaja masih dikomentari: fisika dan kendali
## belum dijalankan. Aktifkan setelah diuji manual di Godot.

var catalog := VehicleCatalog.new()


func _ready() -> void:
	if not catalog.load_from_file():
		push_warning("Modul kendaraan: katalog gagal dimuat penuh.")
