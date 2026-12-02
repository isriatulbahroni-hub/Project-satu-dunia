extends SceneTree
## Uji asap fisika: memuat scene uji berkendara, memastikan mobil bertumpu di lantai,
## bisa melaju bila diberi gas, memakai bahan bakar, dan berhenti bila direm.
## Angka ambang sengaja longgar; ini mendeteksi fisika yang rusak total, bukan kualitas rasa berkendara.
## Jika merah di CI, itu temuan nyata tentang penyetelan fisika, bukan galat uji.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var packed: PackedScene = load("res://modules/vehicles/dev/test_drive.tscn")
	if packed == null:
		push_error("Scene uji berkendara tidak bisa dimuat.")
		quit(1)
		return
	var drive := packed.instantiate()
	root.add_child(drive)
	drive.set("manual_control", false)

	for i in 120:
		await physics_frame
	var v: RaycastVehicle = drive.get("vehicle")
	if v == null:
		push_error("Kendaraan tidak terbentuk di scene uji.")
		quit(1)
		return
	var y := v.global_position.y
	_check(y > 0.1 and y < 2.0, "Mobil harus bertumpu di lantai setelah jatuh (y=%f)." % y)
	_check(v.linear_velocity.length() < 1.0, "Mobil harus diam tanpa gas (v=%f)." % v.linear_velocity.length())

	var start := v.global_position
	v.throttle = 1.0
	for i in 240:
		await physics_frame
	var moved := v.global_position.distance_to(start)
	_check(moved > 5.0, "Mobil harus melaju bila digas (jarak=%f m)." % moved)
	_check(v.linear_velocity.length() > 3.0, "Kecepatan harus naik bila digas (v=%f)." % v.linear_velocity.length())
	_check(v.tank.level_l < v.tank.capacity_l, "Bahan bakar harus berkurang setelah melaju.")
	_check(v.global_position.y > 0.0 and v.global_position.y < 3.0, "Mobil tidak boleh terbang atau amblas saat melaju (y=%f)." % v.global_position.y)

	v.throttle = 0.0
	v.brake = 1.0
	for i in 360:
		await physics_frame
	_check(v.linear_velocity.length() < 3.0, "Mobil harus melambat bila direm (v=%f)." % v.linear_velocity.length())

	if failures > 0:
		quit(1)
		return
	print("Uji berkendara kendaraan lulus.")
	quit()
