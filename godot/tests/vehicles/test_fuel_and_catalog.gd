extends SceneTree
## Uji logika murni modul kendaraan: tangki bahan bakar dan katalog kelas.
## Belum dijalankan oleh penulis; CI Godot (uji.yml) yang akan menjalankannya.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var tank := FuelTank.new(40.0, 8.0)
	_check(is_equal_approx(tank.level_l, 40.0), "Tangki baru harus penuh.")
	var burned := tank.consume_distance(100000.0)
	_check(is_equal_approx(burned, 8.0), "100 km pada 8 L/100km harus memakai 8 L.")
	_check(is_equal_approx(tank.level_l, 32.0), "Sisa bahan bakar salah setelah 100 km.")

	var small := FuelTank.new(4.0, 2.0, 0.1)
	small.consume_distance(1000000.0)
	_check(small.is_empty(), "Tangki harus kosong setelah jarak jauh.")
	_check(small.level_l >= 0.0, "Bahan bakar tidak boleh negatif.")
	_check(is_zero_approx(small.consume_distance(1000.0)), "Tangki kosong tidak boleh memakai bahan bakar.")

	var added := tank.fill(100.0)
	_check(is_equal_approx(added, 8.0), "Pengisian harus dibatasi sisa ruang.")
	_check(tank.space_l() <= 0.0001, "Tangki harus penuh setelah pengisian berlebih.")
	_check(FuelTank.quote_cost(5.0, 10000) == 50000, "Kuotasi biaya salah.")
	_check(FuelTank.quote_cost(-1.0, 10000) == 0, "Liter negatif harus berbiaya 0.")

	var catalog := VehicleCatalog.new()
	_check(catalog.load_from_file(), "Katalog kendaraan gagal dimuat penuh.")
	for id in ["mobil_penumpang", "pikap", "angkot", "bus", "truk", "motor"]:
		_check(not catalog.get_spec(id).is_empty(), "Kelas hilang: " + id)
	_check(catalog.make_tank("tidak_ada") == null, "Kelas tak dikenal harus null.")
	var car := catalog.get_spec("mobil_penumpang")
	_check(VehicleCatalog.grip_for(car, "wet") < VehicleCatalog.grip_for(car, "dry"), "Jalan basah harus kurang licin daripada kering.")
	_check(VehicleCatalog.grip_for(car, "flooded") < VehicleCatalog.grip_for(car, "wet"), "Banjir harus paling licin.")
	_check(not VehicleCatalog.validate_spec({"id": "x"}).is_empty(), "Spesifikasi tak lengkap harus ditolak.")

	if failures > 0:
		quit(1)
		return
	print("Uji kendaraan lulus.")
	quit()
