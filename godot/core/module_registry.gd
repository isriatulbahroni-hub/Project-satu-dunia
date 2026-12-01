extends RefCounted
## Daftar modul yang dimuat otomatis oleh ModuleHost saat game dimulai.
## Pemilik modul mengaktifkan barisnya sendiri dengan menghapus tanda '#'.
## Satu baris per modul agar tidak ada konflik penggabungan.
## Setiap entri adalah jalur scene (.tscn) atau skrip (.gd) bertipe Node.

const MODULES: Array[String] = [
	# "res://modules/weather/module.tscn",      # G1-A6
	# "res://modules/vehicles/module.tscn",     # G1-A4
	# "res://modules/characters/module.tscn",   # G1-A7
	# "res://modules/ui/module.tscn",           # G1-A8
	# "res://modules/network/module.tscn",      # G1-A5
]
