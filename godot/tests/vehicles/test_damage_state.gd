extends SceneTree
## Uji logika kerusakan dan perawatan kendaraan.
## Belum dijalankan oleh penulis; CI Godot (uji.yml) yang menjalankannya.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var d := DamageState.new()
	_check(is_zero_approx(d.apply_impact(2.0, 1200.0)), "Benturan pelan tidak boleh merusak.")
	_check(is_equal_approx(d.body_health, 100.0), "Bodi harus utuh setelah benturan pelan.")

	var dmg := d.apply_impact(13.0, 1200.0)  # over = 10 -> 100 * 0.4 * 1.0 = 40
	_check(is_equal_approx(dmg, 40.0), "Kerusakan benturan 13 m/s pada 1200 kg harus 40.")
	_check(is_equal_approx(d.body_health, 60.0), "Sisa bodi salah.")

	var light := DamageState.new()
	var heavy := DamageState.new()
	var light_dmg := light.apply_impact(8.0, 110.0)
	var heavy_dmg := heavy.apply_impact(8.0, 9000.0)
	_check(light_dmg > heavy_dmg, "Kendaraan ringan harus rusak lebih parah.")

	var wreck := DamageState.new()
	wreck.apply_impact(100.0, 1200.0)
	_check(wreck.body_health >= 0.0, "Bodi tidak boleh negatif.")
	_check(wreck.is_wrecked(), "Benturan sangat keras harus menghancurkan kendaraan.")
	_check(is_zero_approx(wreck.performance_factor()), "Kendaraan hancur tidak boleh punya tenaga.")

	var wear := DamageState.new()
	wear.add_distance(100000.0)
	_check(is_equal_approx(wear.engine_wear, 2.0), "Keausan mesin 100 km harus 2.")
	_check(is_equal_approx(wear.tire_wear, 5.0), "Keausan ban 100 km harus 5.")
	var rough := DamageState.new()
	rough.add_distance(100000.0, true, true)
	_check(rough.tire_wear > wear.tire_wear, "Jalan rusak harus mengausi ban lebih cepat.")
	_check(rough.engine_wear > wear.engine_wear, "Banjir harus merusak mesin lebih cepat.")

	var worn := DamageState.new()
	worn.add_distance(100000000.0)
	_check(worn.engine_wear <= 100.0 and worn.tire_wear <= 100.0, "Keausan dibatasi 100.")
	_check(worn.performance_factor() >= 0.3, "Pengali tenaga minimal 0.3.")
	_check(worn.grip_factor() >= 0.4, "Pengali grip minimal 0.4.")

	var rates := {"body": 10000, "engine": 20000, "tire": 5000}
	var r := DamageState.new()
	r.body_health = 90.0
	r.engine_wear = 5.0
	r.tire_wear = 10.0
	_check(r.repair_cost_idr(rates) == 100000 + 100000 + 50000, "Biaya perbaikan salah.")
	r.repair_all()
	_check(r.repair_cost_idr(rates) == 0, "Setelah perbaikan biaya harus 0.")

	var copy := DamageState.new()
	copy.from_dict({"body_health": 150.0, "engine_wear": -5.0, "tire_wear": 30.0})
	_check(is_equal_approx(copy.body_health, 100.0), "from_dict harus membatasi ke 100.")
	_check(is_zero_approx(copy.engine_wear), "from_dict harus membatasi ke 0.")
	_check(is_equal_approx(copy.to_dict()["tire_wear"], 30.0), "to_dict harus mengembalikan nilai yang sama.")

	if failures > 0:
		quit(1)
		return
	print("Uji kerusakan kendaraan lulus.")
	quit()
