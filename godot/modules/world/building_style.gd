class_name BuildingStyle
extends RefCounted
## Menentukan gaya visual satu bangunan dari data peta (G1-A3).
##
## Aturan utama: tag OSM selalu menang. Bila data tidak menyebut sesuatu
## (tinggi, bentuk atap, warna), gaya diperkirakan dari fungsi dan luas denah
## dengan pengacak deterministik per ID bangunan (hasil sama di setiap klien).
## Hasil perkiraan ditandai di `estimated` supaya tidak dikira data nyata.

enum Facade { BLANK = 0, PUNCHED = 1, RIBBON = 2, CURTAIN = 3, SHOPFRONT = 4, GRAND = 5 }

## Bila true, tinggi `estimated` dari pipeline (7,5 m / 12 m) diganti perkiraan
## per kategori agar kota tidak seragam. Tinggi bertag OSM tidak pernah diubah.
const VARY_ESTIMATED_HEIGHTS := true

const HOUSE_WALLS: Array[String] = ["#e8dcc4", "#d9c9a3", "#efe6d2", "#cfd8c4", "#c8d6dc", "#e3c2a8", "#f1efe8", "#d7b9a0", "#bfc9a8"]
const SHOP_WALLS: Array[String] = ["#d9d2c3", "#e6d9b8", "#c9c4b8", "#d8c0a4", "#cdd3d0", "#e9e3d3"]
const OFFICE_WALLS: Array[String] = ["#aeb3b4", "#c5c8c6", "#9aa3a6", "#bdb7aa", "#a7b1b5"]
const GLASS_WALLS: Array[String] = ["#7e949c", "#6f8791", "#8aa0a6", "#76909b"]
const CIVIC_WALLS: Array[String] = ["#efe9d8", "#e6dcc2", "#f3efe3"]
const ROOF_TILES: Array[String] = ["#b4553a", "#a8492f", "#c0623f", "#9d4a35", "#8e8a86", "#6f7b86"]
const ROOF_METAL: Array[String] = ["#7c8588", "#8d9496", "#6e7679"]


static func seed_of(id: String) -> int:
	# FNV-1a 32 bit: stabil di semua platform, tidak bergantung pada hash() engine.
	var h := 2166136261
	for byte in id.to_utf8_buffer():
		h = h ^ int(byte)
		h = (h * 16777619) & 0xFFFFFFFF
	return h


static func polygon_area(polygon: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5


static func footprint_bounds(polygon: PackedVector2Array) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in polygon:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	return Rect2(lo, hi - lo)


## Perbandingan luas denah dan luas cangkang cembungnya (1 = cembung sempurna).
static func convexity(polygon: PackedVector2Array) -> float:
	var hull := Geometry2D.convex_hull(polygon)
	var hull_area := polygon_area(hull)
	if hull_area < 0.0001:
		return 1.0
	return clampf(polygon_area(polygon) / hull_area, 0.0, 1.0)


static func category_of(building: Dictionary, area: float) -> String:
	var type := str(building.get("type", "yes")).to_lower()
	var function_name := str(building.get("function", "")).to_lower()
	var name := str(building.get("name", "")).to_lower()
	if type in ["mosque", "masjid"] or name.begins_with("masjid") or name.begins_with("mushola") or name.begins_with("musholla"):
		return "mosque"
	if type in ["church", "chapel", "cathedral", "temple", "synagogue", "shrine"]:
		return "church"
	if type in ["school", "kindergarten", "university", "college"] or function_name == "education":
		return "school"
	if type in ["hospital", "clinic"] or function_name == "health":
		return "hospital"
	if type == "hotel":
		return "hotel"
	if type in ["apartments", "dormitory"]:
		return "apartment"
	if type in ["parking", "garage", "garages"]:
		return "parking"
	if type in ["power_substation", "transformer_tower", "service", "industrial", "warehouse", "transportation", "train_station", "roof", "shed", "hut", "kiosk"]:
		return "utility"
	if type in ["office", "government_office", "governor_office", "embassy", "bank", "government", "civic", "public"] or function_name == "civic":
		return "office"
	if type in ["commercial", "retail", "supermarket", "mall"] or function_name == "commercial":
		return "commercial"
	if type in ["house", "residential", "detached", "terrace", "bungalow", "semidetached_house"] or function_name == "residential":
		return "house"
	# building=yes tanpa fungsi: tebak dari luas denah.
	if area < 22.0:
		return "utility"
	if area < 230.0:
		return "house"
	if area < 700.0:
		return "shophouse"
	return "commercial"


static func _pick(colors: Array[String], rng: RandomNumberGenerator) -> Color:
	var base := Color(colors[rng.randi() % colors.size()])
	# Variasi kecil agar tidak ada dua dinding yang persis sama.
	var shift := rng.randf_range(-0.035, 0.035)
	return Color(clampf(base.r + shift, 0.0, 1.0), clampf(base.g + shift, 0.0, 1.0), clampf(base.b + shift, 0.0, 1.0))


static func _tag_color(value: String, fallback: Color) -> Color:
	if value.is_empty():
		return fallback
	return Color.from_string(value, fallback)


static func _material_color(material_tag: String) -> Color:
	match material_tag.to_lower().split(";")[0].strip_edges():
		"brick":
			return Color("#a87967")
		"concrete":
			return Color("#9e9a8f")
		"glass":
			return Color("#82989b")
		"stone":
			return Color("#aaa493")
		"wood":
			return Color("#96795a")
		"metal":
			return Color("#737f82")
	return Color(0, 0, 0, 0)


## Hasil: kamus gaya. Kunci:
## category, seed, floors, floor_height, wall_height, color, facade, bay_width,
## roof_shape, roof_height, roof_color, parapet, rooftop_units, water_tank,
## podium_height, tower_inset, mosque_dome, estimated (daftar bagian yang diperkirakan).
static func classify(building: Dictionary, polygon: PackedVector2Array) -> Dictionary:
	var id := str(building.get("id", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of(id) if not id.is_empty() else 1
	var area := polygon_area(polygon)
	var bounds := footprint_bounds(polygon)
	var span_min := minf(bounds.size.x, bounds.size.y)
	var category := category_of(building, area)
	var estimated: Array[String] = []

	# --- Tinggi dan jumlah lantai ---
	var declared := clampf(float(building.get("height", 7.5)), 3.0, 120.0)
	var height_source := str(building.get("height_source", ""))
	var levels := float(building.get("levels", 0.0))
	var floor_height := 3.1
	var ground_extra := 0.0
	match category:
		"house":
			floor_height = 3.0
		"shophouse":
			floor_height = 3.3
		"commercial", "office":
			floor_height = 3.8
			ground_extra = 1.2
		"hotel":
			floor_height = 3.4
			ground_extra = 1.0
		"apartment":
			floor_height = 3.1
		"school":
			floor_height = 3.5
		"hospital":
			floor_height = 3.8
		"utility":
			floor_height = 4.0
		"parking":
			floor_height = 2.9
		"mosque", "church":
			floor_height = 4.0
	var wall_height := declared
	var floors := maxi(1, roundi((declared - ground_extra) / floor_height))
	if height_source == "estimated" and VARY_ESTIMATED_HEIGHTS:
		match category:
			"house":
				floors = 1 if rng.randf() < 0.6 else 2
				if span_min > 9.0 and rng.randf() < 0.3:
					floors += 1
			"shophouse":
				floors = rng.randi_range(2, 4)
			"commercial":
				floors = rng.randi_range(3, 7) if area > 700.0 else rng.randi_range(2, 4)
			"office":
				floors = rng.randi_range(4, 9)
			"hotel":
				floors = rng.randi_range(5, 12)
			"apartment":
				floors = rng.randi_range(5, 14)
			"school":
				floors = rng.randi_range(2, 3)
			"hospital":
				floors = rng.randi_range(3, 5)
			"utility":
				floors = 1
			"parking":
				floors = rng.randi_range(3, 5)
			"mosque":
				floors = 1
			"church":
				floors = 1
		wall_height = floors * floor_height + ground_extra
		estimated.append("height")
	elif height_source == "levels" and levels > 0.0:
		floors = maxi(1, roundi(levels))
		floor_height = maxf(2.4, (declared - ground_extra) / float(floors))
	else:
		floor_height = maxf(2.4, (declared - ground_extra) / float(floors))
	if category == "mosque":
		wall_height = maxf(wall_height, 6.0)
	wall_height = clampf(wall_height, 3.0, 120.0)

	# --- Warna dinding ---
	var wall_color := _tag_color(str(building.get("color", "")), Color(0, 0, 0, 0))
	if wall_color.a == 0.0:
		wall_color = _material_color(str(building.get("material", "")))
	var color_from_data := wall_color.a != 0.0
	if not color_from_data:
		match category:
			"house", "shophouse", "school", "apartment":
				wall_color = _pick(HOUSE_WALLS, rng)
			"utility", "parking":
				wall_color = _pick(OFFICE_WALLS, rng)
			"mosque", "church", "hospital":
				wall_color = _pick(CIVIC_WALLS, rng)
			"commercial":
				wall_color = _pick(SHOP_WALLS if wall_height < 20.0 else OFFICE_WALLS, rng)
			"office", "hotel":
				wall_color = _pick(OFFICE_WALLS, rng)
		estimated.append("color")
	wall_color.a = 1.0

	# --- Pola fasad ---
	var facade := Facade.PUNCHED
	var bay_width := 3.2
	match category:
		"house":
			facade = Facade.PUNCHED
			bay_width = 3.4
		"shophouse":
			facade = Facade.SHOPFRONT
			bay_width = 3.6
		"commercial":
			if wall_height >= 24.0:
				facade = Facade.CURTAIN
				bay_width = 2.8
			elif rng.randf() < 0.5:
				facade = Facade.RIBBON
				bay_width = 4.2
			else:
				facade = Facade.SHOPFRONT
				bay_width = 4.0
		"office":
			facade = Facade.CURTAIN if (rng.randf() < 0.55 and wall_height >= 14.0) else Facade.RIBBON
			bay_width = 3.0 if facade == Facade.CURTAIN else 4.4
			if str(building.get("type", "")) in ["government_office", "governor_office", "embassy"]:
				facade = Facade.GRAND
				bay_width = 4.0
		"hotel":
			facade = Facade.RIBBON if rng.randf() < 0.5 else Facade.PUNCHED
			bay_width = 3.8
		"apartment":
			facade = Facade.PUNCHED
			bay_width = 3.6
		"school":
			facade = Facade.GRAND
			bay_width = 3.6
		"hospital":
			facade = Facade.RIBBON
			bay_width = 3.6
		"parking":
			facade = Facade.RIBBON
			bay_width = 5.0
		"mosque", "church":
			facade = Facade.GRAND
			bay_width = 4.5
		"utility":
			facade = Facade.BLANK
			bay_width = 4.0
	if color_from_data and str(building.get("material", "")).to_lower().begins_with("glass"):
		facade = Facade.CURTAIN
	if facade == Facade.CURTAIN and not color_from_data:
		wall_color = _pick(GLASS_WALLS, rng)

	# --- Atap ---
	var tagged_shape := str(building.get("roof_shape", "")).to_lower()
	var roof_shape := "flat"
	var roof_from_data := false
	if tagged_shape in ["flat", "gabled", "hipped", "pyramidal", "skillion", "mansard", "round", "dome"]:
		roof_shape = tagged_shape
		roof_from_data = true
	else:
		match category:
			"house":
				roof_shape = "gabled" if rng.randf() < 0.55 else "hipped"
			"shophouse":
				roof_shape = "flat" if rng.randf() < 0.75 else "gabled"
			"school":
				roof_shape = "hipped"
			"church":
				roof_shape = "gabled"
			"mosque":
				roof_shape = "pyramidal" if span_min < 14.0 else "flat"
			"utility":
				roof_shape = "skillion" if area < 60.0 else "gabled"
		if roof_shape != "flat":
			estimated.append("roof")
	# Atap miring pada denah rumit tampak aneh: kembali ke datar bila bukan data nyata.
	if not roof_from_data and roof_shape != "flat" and (polygon.size() > 10 or convexity(polygon) < 0.82):
		roof_shape = "flat"
	if not roof_from_data and roof_shape in ["pyramidal", "hipped"] and polygon.size() != 4 and category != "mosque":
		roof_shape = "gabled" if polygon.size() <= 6 else "flat"

	var roof_height := float(building.get("roof_height", 0.0))
	if roof_shape != "flat":
		if roof_height <= 0.0:
			var pitch := 0.5 if category in ["house", "shophouse", "school", "church"] else 0.28
			roof_height = clampf(span_min * pitch * 0.5 + 0.3, 0.9, 4.2)
			if roof_shape == "skillion":
				roof_height = clampf(span_min * 0.18, 0.6, 1.6)
		else:
			roof_height = clampf(roof_height, 0.0, minf(wall_height * 0.45, 12.0))

	var roof_color := _tag_color(str(building.get("roof_color", "")), Color(0, 0, 0, 0))
	if roof_color.a == 0.0:
		roof_color = _material_color(str(building.get("roof_material", "")))
	if roof_color.a == 0.0:
		roof_color = _pick(ROOF_TILES if category in ["house", "shophouse", "school", "church", "mosque"] else ROOF_METAL, rng)
	roof_color.a = 1.0

	# --- Detail atap dan massa ---
	var parapet := 0.0
	var rooftop_units := 0
	var water_tank := false
	if roof_shape == "flat" and area > 45.0:
		parapet = 0.55 if wall_height < 20.0 else 0.9
		if category not in ["house", "mosque", "church"] and area > 80.0:
			rooftop_units = clampi(roundi(area / 260.0) + rng.randi_range(0, 1), 0, 4)
		if category in ["house", "shophouse"] and rng.randf() < 0.5:
			water_tank = true  # tandon air di atap, ciri khas rumah dan ruko Indonesia
	if category == "utility":
		parapet = 0.0
		rooftop_units = 0

	var podium_height := 0.0
	var tower_inset := 0.0
	if category in ["office", "hotel", "commercial", "apartment"] and wall_height >= 36.0 and area >= 420.0 and span_min >= 16.0 and roof_shape == "flat":
		podium_height = ground_extra + floor_height * 3.0
		tower_inset = clampf(span_min * 0.1, 2.0, 5.0)

	return {
		"category": category,
		"seed": seed_of(id),
		"floors": floors,
		"floor_height": floor_height,
		"wall_height": wall_height,
		"color": wall_color,
		"facade": facade,
		"bay_width": bay_width,
		"roof_shape": roof_shape,
		"roof_height": roof_height,
		"roof_color": roof_color,
		"parapet": parapet,
		"rooftop_units": rooftop_units,
		"water_tank": water_tank,
		"podium_height": podium_height,
		"tower_inset": tower_inset,
		"mosque_dome": category == "mosque" and not roof_from_data,
		"estimated": estimated,
	}
