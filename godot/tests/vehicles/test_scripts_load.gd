extends SceneTree
## Mendeteksi galat pemuatan pada skrip kendaraan yang tidak disentuh uji lain
## (raycast_vehicle.gd, module.gd, dan scene uji berkendara). Jika ada galat sintaks, uji ini gagal di CI.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var paths: Array[String] = [
		"res://modules/vehicles/fuel_tank.gd",
		"res://modules/vehicles/vehicle_catalog.gd",
		"res://modules/vehicles/damage_state.gd",
		"res://modules/vehicles/raycast_vehicle.gd",
		"res://modules/vehicles/module.gd",
		"res://modules/vehicles/dev/test_drive.gd",
	]
	for path in paths:
		var script: Variant = load(path)
		var ok: bool = script is GDScript and (script as GDScript).can_instantiate()
		_check(ok, "Skrip gagal dimuat atau tidak bisa dibuat: " + path)

	# Uji perilaku ringan pada kendaraan raycast (tanpa fisika, tanpa pohon scene).
	var catalog := VehicleCatalog.new()
	catalog.load_from_file()
	var spec := catalog.get_spec("mobil_penumpang")
	var tank := catalog.make_tank("mobil_penumpang")
	_check(not spec.is_empty() and tank != null, "Katalog tidak menyediakan mobil_penumpang.")
	if not spec.is_empty() and tank != null:
		var vehicle := RaycastVehicle.new()
		vehicle.setup(spec, tank)
		_check(is_equal_approx(vehicle.mass, float(spec["mass_kg"])), "setup() harus mengatur massa sesuai spesifikasi.")
		vehicle.free()

	if failures > 0:
		quit(1)
		return
	print("Uji pemuatan skrip kendaraan lulus.")
	quit()
