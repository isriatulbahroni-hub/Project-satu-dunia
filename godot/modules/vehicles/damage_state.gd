class_name DamageState
extends RefCounted
## Kerusakan dan perawatan kendaraan: logika murni tanpa node, agar bisa diuji headless.
## Semua nilai 0..100. Server yang menentukan kerusakan dan biaya sebenarnya;
## kelas ini hanya aturan perhitungannya.

const IMPACT_THRESHOLD_MS := 3.0     # tabrakan di bawah ini dianggap tidak merusak
const REFERENCE_MASS_KG := 1200.0

var body_health: float = 100.0
var engine_wear: float = 0.0
var tire_wear: float = 0.0


## Tabrakan. Mengembalikan kerusakan yang benar-benar diterapkan pada bodi.
## Kendaraan lebih ringan rusak lebih parah pada kecepatan yang sama.
func apply_impact(relative_speed_ms: float, mass_kg: float) -> float:
	var over := relative_speed_ms - IMPACT_THRESHOLD_MS
	if over <= 0.0:
		return 0.0
	var mass_factor := clampf(REFERENCE_MASS_KG / maxf(mass_kg, 1.0), 0.3, 2.0)
	var damage := minf(over * over * 0.4 * mass_factor, body_health)
	body_health -= damage
	return damage


## Keausan karena jarak. Jalan rusak mempercepat ban aus; banjir merusak mesin.
func add_distance(distance_m: float, rough_surface: bool = false, flooded: bool = false) -> void:
	if distance_m <= 0.0:
		return
	var km := distance_m / 1000.0
	engine_wear = minf(engine_wear + km * (0.1 if flooded else 0.02), 100.0)
	tire_wear = minf(tire_wear + km * (0.10 if rough_surface else 0.05), 100.0)


func is_wrecked() -> bool:
	return body_health <= 0.0


## Pengali tenaga mesin (0.3..1.0).
func performance_factor() -> float:
	if is_wrecked():
		return 0.0
	var f := 1.0 - (engine_wear / 100.0) * 0.4 - ((100.0 - body_health) / 100.0) * 0.3
	return clampf(f, 0.3, 1.0)


## Pengali daya cengkeram dari ban (0.4..1.0). Dikalikan dengan grip permukaan.
func grip_factor() -> float:
	return clampf(1.0 - (tire_wear / 100.0) * 0.5, 0.4, 1.0)


## Biaya perbaikan (rupiah, bilangan bulat). rates: tarif per poin kerusakan,
## kunci "body", "engine", "tire". Tarif asli datang dari server.
func repair_cost_idr(rates: Dictionary) -> int:
	var cost := (100.0 - body_health) * float(rates.get("body", 0)) \
		+ engine_wear * float(rates.get("engine", 0)) \
		+ tire_wear * float(rates.get("tire", 0))
	return roundi(maxf(cost, 0.0))


func repair_all() -> void:
	body_health = 100.0
	engine_wear = 0.0
	tire_wear = 0.0


func to_dict() -> Dictionary:
	return {"body_health": body_health, "engine_wear": engine_wear, "tire_wear": tire_wear}


func from_dict(data: Dictionary) -> void:
	body_health = clampf(float(data.get("body_health", 100.0)), 0.0, 100.0)
	engine_wear = clampf(float(data.get("engine_wear", 0.0)), 0.0, 100.0)
	tire_wear = clampf(float(data.get("tire_wear", 0.0)), 0.0, 100.0)
