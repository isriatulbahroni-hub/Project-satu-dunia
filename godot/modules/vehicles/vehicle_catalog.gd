class_name VehicleCatalog
extends RefCounted
## Memuat kelas kendaraan dari JSON (berbasis data, bukan hardcode).

const DEFAULT_PATH := "res://modules/vehicles/data/vehicle_classes.json"
const REQUIRED_KEYS: Array[String] = [
	"id", "name_id", "category", "fuel_type", "mass_kg", "tank_l",
	"consumption_l_per_100km", "max_speed_kmh", "engine_power_kw",
	"seats", "wheels", "grip_dry", "grip_wet", "grip_flooded",
]

var specs: Dictionary = {}


## Mengembalikan daftar pesan galat; kosong berarti valid.
static func validate_spec(spec: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not spec.has(key):
			errors.append("kunci hilang: " + key)
	if errors.is_empty():
		if float(spec["mass_kg"]) <= 0.0:
			errors.append("mass_kg harus > 0")
		if float(spec["tank_l"]) <= 0.0:
			errors.append("tank_l harus > 0")
		if float(spec["consumption_l_per_100km"]) <= 0.0:
			errors.append("consumption_l_per_100km harus > 0")
		if int(spec["wheels"]) < 2:
			errors.append("wheels harus >= 2")
	return errors


func load_from_file(path: String = DEFAULT_PATH) -> bool:
	specs.clear()
	if not FileAccess.file_exists(path):
		push_warning("VehicleCatalog: berkas tidak ada: " + path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("classes"):
		push_warning("VehicleCatalog: format JSON tidak sesuai: " + path)
		return false
	var ok := true
	for entry in (parsed as Dictionary)["classes"]:
		if typeof(entry) != TYPE_DICTIONARY:
			ok = false
			continue
		var problems := validate_spec(entry)
		if problems.is_empty():
			specs[String(entry["id"])] = entry
		else:
			ok = false
			push_warning("VehicleCatalog: spesifikasi ditolak: " + str(problems))
	return ok


func get_spec(id: String) -> Dictionary:
	return specs.get(id, {})


func make_tank(id: String) -> FuelTank:
	var spec := get_spec(id)
	if spec.is_empty():
		return null
	return FuelTank.new(float(spec["tank_l"]), float(spec["consumption_l_per_100km"]))


## condition: "dry" | "wet" | "flooded" (kontrak dari modul cuaca; nilai lain dianggap kering).
static func grip_for(spec: Dictionary, condition: String) -> float:
	match condition:
		"wet":
			return float(spec.get("grip_wet", 0.7))
		"flooded":
			return float(spec.get("grip_flooded", 0.3))
		_:
			return float(spec.get("grip_dry", 1.0))
