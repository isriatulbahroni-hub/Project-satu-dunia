extends Node
## Memuat modul yang terdaftar di core/module_registry.gd (autoload 'ModuleHost').
## Registri kosong = tidak melakukan apa pun.
## Selama kode prototipe masih ada di scripts/main.gd, modul dipasang sebagai anak
## scene utama dan mencari objek yang dibutuhkan lewat antarmuka yang disepakati.

const Registry = preload("res://core/module_registry.gd")

var loaded_modules: Array[Node] = []


func _ready() -> void:
	if Registry.MODULES.is_empty():
		return
	# Tunggu satu frame agar scene utama sudah terpasang.
	await get_tree().process_frame
	var host: Node = get_tree().current_scene
	if host == null:
		push_warning("ModuleHost: scene utama belum tersedia; modul tidak dimuat.")
		return
	for path in Registry.MODULES:
		_load_module(path, host)


func _load_module(path: String, host: Node) -> void:
	if not ResourceLoader.exists(path):
		push_warning("ModuleHost: modul tidak ditemukan: " + path)
		return
	var resource: Resource = load(path)
	var instance: Node = null
	if resource is PackedScene:
		instance = (resource as PackedScene).instantiate()
	elif resource is GDScript:
		var created: Variant = (resource as GDScript).new()
		if created is Node:
			instance = created
	if instance == null:
		push_warning("ModuleHost: bukan scene atau skrip bertipe Node: " + path)
		return
	host.add_child(instance)
	loaded_modules.append(instance)
	EventBus.module_ready.emit(path.get_base_dir().get_file())
