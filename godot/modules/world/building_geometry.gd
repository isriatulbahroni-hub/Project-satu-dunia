class_name BuildingGeometry
extends RefCounted
## Pembangun geometri bangunan (G1-A3). Murni logika: tidak memakai scene tree,
## jadi bisa diuji tanpa tampilan.
##
## Keluaran per bangunan ditambahkan ke tiga penampung:
##   walls   dinding berfasad (dirender dengan shader building_facade)
##   details atap, parapet, kubah, unit atap (warna per titik, material biasa)
##   simple  versi sangat sederhana untuk jarak jauh (LOD)
## serta `collision` (segitiga dinding untuk bentuk tabrakan).
##
## Urutan sisi segitiga: Godot menganggap sisi depan = searah jarum jam. Semua segitiga
## lewat `_emit`, yang membalik urutan bila perlu supaya cocok dengan normal yang diminta.

class Buf extends RefCounted:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()

	func triangle_count() -> int:
		return vertices.size() / 3

	func to_arrays() -> Array:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		return arrays

	func to_mesh_surface(mesh: ArrayMesh) -> int:
		if vertices.is_empty():
			return -1
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, to_arrays())
		return mesh.get_surface_count() - 1


## Hasil satu kali pembangunan banyak bangunan.
class Result extends RefCounted:
	var walls := Buf.new()
	var details := Buf.new()
	var simple := Buf.new()
	var collision := PackedVector3Array()
	var building_count := 0
	var window_cells := 0
	var pitched_roofs := 0
	var rooftop_units := 0
	var stepped := 0
	var domes := 0
	var tagged_roofs := 0
	var skipped := 0


static func polygon_from_building(building: Dictionary) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for item in building.get("points", []):
		if item is Array and item.size() >= 2:
			var p := Vector2(float(item[0]), float(item[1]))
			if polygon.is_empty() or not polygon[polygon.size() - 1].is_equal_approx(p):
				polygon.append(p)
	# cincin tertutup: buang titik penutup yang sama dengan titik awal
	if polygon.size() > 3 and polygon[0].is_equal_approx(polygon[polygon.size() - 1]):
		polygon.remove_at(polygon.size() - 1)
	return polygon


## Bangun semua bangunan dalam daftar (koordinat sudah lokal terhadap sel/dunia).
static func build(buildings: Array) -> Result:
	var result := Result.new()
	for value in buildings:
		if typeof(value) != TYPE_DICTIONARY:
			continue
		if not add_building(result, value):
			result.skipped += 1
	return result


static func add_building(result: Result, building: Dictionary) -> bool:
	var polygon := polygon_from_building(building)
	if polygon.size() < 3:
		return false
	var area := BuildingStyle.polygon_area(polygon)
	if area < 1.0:
		return false
	var style := BuildingStyle.classify(building, polygon)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(style["seed"]) ^ 0x5bd1e995
	var wall_color: Color = style["color"]
	var roof_color: Color = style["roof_color"]
	var wall_height: float = style["wall_height"]
	var bottom := clampf(float(building.get("min_height", 0.0)), 0.0, wall_height - 0.5)
	if bottom <= 0.0 and float(building.get("min_level", 0.0)) > 0.0:
		bottom = clampf(float(building.get("min_level", 0.0)) * 3.0, 0.0, wall_height - 0.5)
	var signed := _signed_area(polygon)
	var uoffset := float(rng.randi() % 997)

	_add_collision(result.collision, polygon, bottom, wall_height, signed)
	_add_simple(result.simple, polygon, bottom, wall_height, wall_color, roof_color, str(style["roof_shape"]), float(style["roof_height"]))

	var podium: float = style["podium_height"]
	var tower_polygon := PackedVector2Array()
	if podium > 0.0:
		tower_polygon = _inset_polygon(polygon, float(style["tower_inset"]))
		if tower_polygon.size() < 3 or BuildingStyle.polygon_area(tower_polygon) < area * 0.35:
			podium = 0.0
			tower_polygon = PackedVector2Array()

	if podium > 0.0:
		_add_walls(result, polygon, bottom, podium, style, signed, uoffset)
		_add_flat_roof(result.details, polygon, podium, Color("#7d7f7c"))
		_add_parapet(result.details, polygon, podium, 0.5, wall_color, signed)
		var tower_signed := _signed_area(tower_polygon)
		_add_walls(result, tower_polygon, podium, wall_height, style, tower_signed, uoffset + 13.0)
		_add_flat_roof(result.details, tower_polygon, wall_height, Color("#7d7f7c"))
		_add_parapet(result.details, tower_polygon, wall_height, float(style["parapet"]), wall_color, tower_signed)
		_add_rooftop(result, tower_polygon, wall_height, style, rng)
		result.stepped += 1
	else:
		_add_walls(result, polygon, bottom, wall_height, style, signed, uoffset)
		var shape: String = style["roof_shape"]
		if shape == "flat":
			_add_flat_roof(result.details, polygon, wall_height, roof_color.darkened(0.1))
			if float(style["parapet"]) > 0.0:
				_add_parapet(result.details, polygon, wall_height, float(style["parapet"]), wall_color, signed)
			_add_rooftop(result, polygon, wall_height, style, rng)
		else:
			if _add_pitched_roof(result.details, polygon, wall_height, float(style["roof_height"]), shape, roof_color, building, str(style["category"])):
				result.pitched_roofs += 1
			else:
				_add_flat_roof(result.details, polygon, wall_height, roof_color.darkened(0.1))
		if bool(style["mosque_dome"]) or str(style["category"]) == "mosque":
			if _add_mosque_features(result.details, polygon, wall_height, wall_color, rng):
				result.domes += 1
	if str(building.get("roof_shape", "")) != "":
		result.tagged_roofs += 1
	result.building_count += 1
	return true


# ---------------------------------------------------------------- dasar

static func _signed_area(polygon: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func _outward_normal(a: Vector2, b: Vector2, signed: float) -> Vector3:
	var d := b - a
	var n := Vector3(d.y, 0.0, -d.x)
	if signed < 0.0:
		n = -n
	return n.normalized()


static func _inset_polygon(polygon: PackedVector2Array, distance: float) -> PackedVector2Array:
	var results := Geometry2D.offset_polygon(polygon, -distance, Geometry2D.JOIN_MITER)
	var best := PackedVector2Array()
	var best_area := 0.0
	for candidate in results:
		var candidate_area := BuildingStyle.polygon_area(candidate)
		if candidate_area > best_area:
			best = candidate
			best_area = candidate_area
	return best


static func _emit(buf: Buf, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, size := Vector2.ZERO) -> void:
	var cross := (b - a).cross(c - a)
	if cross.length_squared() < 0.000001:
		return
	if cross.dot(normal) > 0.0:
		# arah putar terbalik: tukar b dan c agar sisi depan searah jarum jam
		var tv := b
		b = c
		c = tv
		var tu := ub
		ub = uc
		uc = tu
	buf.vertices.append(a)
	buf.vertices.append(b)
	buf.vertices.append(c)
	buf.normals.append(normal)
	buf.normals.append(normal)
	buf.normals.append(normal)
	buf.colors.append(color)
	buf.colors.append(color)
	buf.colors.append(color)
	buf.uvs.append(ua)
	buf.uvs.append(ub)
	buf.uvs.append(uc)
	buf.uv2s.append(size)
	buf.uv2s.append(size)
	buf.uv2s.append(size)


## Segitiga bervarian normal otomatis untuk atap dan detail.
## `inside` titik di dalam massa bangunan: dipakai menentukan arah sisi tegak.
static func _emit_auto(buf: Buf, a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		return
	n = n.normalized()
	if absf(n.y) > 0.25:
		if n.y < 0.0:
			n = -n
	else:
		var center := (a + b + c) / 3.0
		var away := Vector3(center.x - inside.x, 0.0, center.z - inside.z)
		if n.dot(away) < 0.0:
			n = -n
	_emit(buf, a, b, c, n, color)


# ---------------------------------------------------------------- dinding

static func _add_collision(faces: PackedVector3Array, polygon: PackedVector2Array, y0: float, y1: float, signed: float) -> void:
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		if (b - a).length_squared() < 0.0004:
			continue
		var n := _outward_normal(a, b, signed)
		var a0 := Vector3(a.x, y0, a.y)
		var b0 := Vector3(b.x, y0, b.y)
		var a1 := Vector3(a.x, y1, a.y)
		var b1 := Vector3(b.x, y1, b.y)
		for tri in [[a0, a1, b1], [a0, b1, b0]]:
			var cross: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
			if cross.dot(n) > 0.0:
				faces.append(tri[0])
				faces.append(tri[2])
				faces.append(tri[1])
			else:
				faces.append(tri[0])
				faces.append(tri[1])
				faces.append(tri[2])


static func _add_walls(result: Result, polygon: PackedVector2Array, y0: float, y1: float, style: Dictionary, signed: float, uoffset: float) -> void:
	var wall_color: Color = style["color"]
	var facade: int = style["facade"]
	var bay_width: float = style["bay_width"]
	var floor_height: float = style["floor_height"]
	var height := y1 - y0
	var floors := maxi(1, roundi(height / floor_height))
	var cell_h := height / float(floors)
	var running := uoffset
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var length := a.distance_to(b)
		if length < 0.05:
			continue
		var n := _outward_normal(a, b, signed)
		var this_facade := facade
		if length < 1.6 or height < 2.2:
			this_facade = BuildingStyle.Facade.BLANK
		var bays := maxi(1, roundi(length / bay_width))
		var cell_w := length / float(bays)
		var color := Color(wall_color.r, wall_color.g, wall_color.b, float(this_facade) / 10.0)
		var a0 := Vector3(a.x, y0, a.y)
		var b0 := Vector3(b.x, y0, b.y)
		var a1 := Vector3(a.x, y1, a.y)
		var b1 := Vector3(b.x, y1, b.y)
		var ua0 := Vector2(running, 0.0)
		var ub0 := Vector2(running + bays, 0.0)
		var ua1 := Vector2(running, floors)
		var ub1 := Vector2(running + bays, floors)
		var size := Vector2(cell_w, cell_h)
		_emit(result.walls, a0, a1, b1, n, color, ua0, ua1, ub1, size)
		_emit(result.walls, a0, b1, b0, n, color, ua0, ub1, ub0, size)
		if this_facade != BuildingStyle.Facade.BLANK:
			result.window_cells += bays * floors
		running += float(bays) + 1.0


# ---------------------------------------------------------------- atap

static func _add_flat_roof(buf: Buf, polygon: PackedVector2Array, y: float, color: Color) -> void:
	var tris := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, tris.size(), 3):
		var a := polygon[tris[i]]
		var b := polygon[tris[i + 1]]
		var c := polygon[tris[i + 2]]
		_emit(buf, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), Vector3.UP, color)


static func _add_parapet(buf: Buf, polygon: PackedVector2Array, y: float, height: float, wall_color: Color, signed: float) -> void:
	if height <= 0.0:
		return
	var thickness := 0.22
	var outer_color := Color(wall_color.r, wall_color.g, wall_color.b)
	var cap_color := outer_color.lightened(0.18)
	var inner_color := outer_color.darkened(0.12)
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		if a.distance_squared_to(b) < 0.25:
			continue
		var n := _outward_normal(a, b, signed)
		var inward := Vector2(-n.x, -n.z) * thickness
		var ai := a + inward
		var bi := b + inward
		var top := y + height
		var a0 := Vector3(a.x, y, a.y)
		var b0 := Vector3(b.x, y, b.y)
		var a1 := Vector3(a.x, top, a.y)
		var b1 := Vector3(b.x, top, b.y)
		var ai1 := Vector3(ai.x, top, ai.y)
		var bi1 := Vector3(bi.x, top, bi.y)
		var ai0 := Vector3(ai.x, y, ai.y)
		var bi0 := Vector3(bi.x, y, bi.y)
		_emit(buf, a0, a1, b1, n, outer_color)
		_emit(buf, a0, b1, b0, n, outer_color)
		_emit(buf, a1, ai1, bi1, Vector3.UP, cap_color)
		_emit(buf, a1, bi1, b1, Vector3.UP, cap_color)
		var inner_n := -n
		_emit(buf, ai0, ai1, bi1, inner_n, inner_color)
		_emit(buf, ai0, bi1, bi0, inner_n, inner_color)


## Atap miring dengan tritisan. Mengembalikan false bila bentuk tidak cocok.
static func _add_pitched_roof(buf: Buf, polygon: PackedVector2Array, wall_y: float, roof_height: float, shape: String, color: Color, building: Dictionary, category: String) -> bool:
	if roof_height <= 0.05:
		return false
	var eave := polygon
	var overhang := 0.45 if category in ["house", "shophouse", "school", "church"] else 0.0
	var eave_y := wall_y
	if overhang > 0.0:
		var grown := Geometry2D.offset_polygon(polygon, overhang, Geometry2D.JOIN_MITER)
		if grown.size() == 1 and grown[0].size() >= 3:
			eave = grown[0]
			eave_y = wall_y - 0.22
	var center := Vector2.ZERO
	for p in eave:
		center += p
	center /= float(eave.size())
	var axis := _longest_axis(eave)
	if str(building.get("roof_orientation", "")).to_lower() == "across":
		axis = Vector2(-axis.y, axis.x)
	var degrees := _roof_direction_degrees(str(building.get("roof_direction", "")))
	if degrees >= 0.0:
		var radians := deg_to_rad(degrees)
		axis = Vector2(sin(radians), -cos(radians))
	var perp := Vector2(-axis.y, axis.x)
	var min_proj := INF
	var max_proj := -INF
	var min_perp := INF
	var max_perp := -INF
	for p in eave:
		var d := p.dot(axis)
		min_proj = minf(min_proj, d)
		max_proj = maxf(max_proj, d)
		var q := p.dot(perp)
		min_perp = minf(min_perp, q)
		max_perp = maxf(max_perp, q)
	var length := max_proj - min_proj
	var width := max_perp - min_perp
	if length < 0.5 or width < 0.5:
		return false
	var ridge_start := center + axis * (min_proj - center.dot(axis))
	var ridge_end := center + axis * (max_proj - center.dot(axis))
	match shape:
		"pyramidal", "round", "dome":
			ridge_start = center
			ridge_end = center
		"hipped":
			var inset := minf(width * 0.5, length * 0.4)
			ridge_start += axis * inset
			ridge_end -= axis * inset
		"skillion":
			pass
	var inside := Vector3(center.x, eave_y, center.y)
	var low_side := min_perp
	for i in range(eave.size()):
		var a := eave[i]
		var b := eave[(i + 1) % eave.size()]
		if a.distance_squared_to(b) < 0.0004:
			continue
		var ta := _roof_top(a, axis, perp, ridge_start, ridge_end, shape, low_side, width)
		var tb := _roof_top(b, axis, perp, ridge_start, ridge_end, shape, low_side, width)
		var a_lo := Vector3(a.x, eave_y, a.y)
		var b_lo := Vector3(b.x, eave_y, b.y)
		var a_hi := Vector3(ta.x, eave_y + roof_height * ta.z, ta.y)
		var b_hi := Vector3(tb.x, eave_y + roof_height * tb.z, tb.y)
		_emit_auto(buf, a_lo, b_lo, b_hi, color, inside)
		_emit_auto(buf, a_lo, b_hi, a_hi, color, inside)
	# alas atap miring (agar tidak tembus pandang dari bawah)
	_add_flat_roof(buf, eave, eave_y - 0.02, color.darkened(0.35))
	return true


## Titik puncak atap yang berpasangan dengan titik tepi `p`: (x, z, tinggi relatif 0..1).
static func _roof_top(p: Vector2, axis: Vector2, perp: Vector2, ridge_start: Vector2, ridge_end: Vector2, shape: String, low_side: float, width: float) -> Vector3:
	if shape == "skillion":
		var rel := clampf((p.dot(perp) - low_side) / maxf(width, 0.001), 0.0, 1.0)
		return Vector3(p.x, p.y, rel)
	var s := ridge_start.dot(axis)
	var e := ridge_end.dot(axis)
	var ridge_point := ridge_start
	if not is_equal_approx(s, e):
		var w := clampf((p.dot(axis) - s) / (e - s), 0.0, 1.0)
		ridge_point = ridge_start.lerp(ridge_end, w)
	return Vector3(ridge_point.x, ridge_point.y, 1.0)


static func _longest_axis(polygon: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for p in polygon:
		center += p
	center /= float(polygon.size())
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for p in polygon:
		var o := p - center
		xx += o.x * o.x
		yy += o.y * o.y
		xy += o.x * o.y
	var angle := 0.5 * atan2(2.0 * xy, xx - yy)
	return Vector2(cos(angle), sin(angle)).normalized()


static func _roof_direction_degrees(value: String) -> float:
	var normalized := value.strip_edges().to_upper()
	if normalized.is_valid_float():
		return fposmod(normalized.to_float(), 360.0)
	var compass := {"N": 0.0, "NE": 45.0, "E": 90.0, "SE": 135.0, "S": 180.0, "SW": 225.0, "W": 270.0, "NW": 315.0}
	return float(compass.get(normalized, -1.0))


# ---------------------------------------------------------------- detail atap

static func _add_box(buf: Buf, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(center + Vector3(h.x * sx, h.y * sy, h.z * sz))
	# indeks sudut: bit 4 = x, bit 2 = y, bit 1 = z
	var faces := [
		[[4, 6, 7, 5], Vector3.RIGHT],
		[[0, 1, 3, 2], Vector3.LEFT],
		[[2, 3, 7, 6], Vector3.UP],
		[[0, 4, 5, 1], Vector3.DOWN],
		[[1, 5, 7, 3], Vector3.BACK],
		[[0, 2, 6, 4], Vector3.FORWARD],
	]
	for face in faces:
		var idx: Array = face[0]
		var n: Vector3 = face[1]
		var shade := color.lightened(0.08) if n == Vector3.UP else (color.darkened(0.1) if n.y == 0.0 and absf(n.x) > 0.5 else color)
		_emit(buf, corners[idx[0]], corners[idx[1]], corners[idx[2]], n, shade)
		_emit(buf, corners[idx[0]], corners[idx[2]], corners[idx[3]], n, shade)


static func _add_cylinder(buf: Buf, center: Vector3, radius: float, height: float, sides: int, color: Color) -> void:
	var y0 := center.y - height * 0.5
	var y1 := center.y + height * 0.5
	for i in range(sides):
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var p0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var n := ((p0 + p1) * 0.5).normalized()
		var b0 := center + p0
		var b1 := center + p1
		_emit(buf, Vector3(b0.x, y0, b0.z), Vector3(b0.x, y1, b0.z), Vector3(b1.x, y1, b1.z), n, color)
		_emit(buf, Vector3(b0.x, y0, b0.z), Vector3(b1.x, y1, b1.z), Vector3(b1.x, y0, b1.z), n, color)
		_emit(buf, Vector3(center.x, y1, center.z), Vector3(b1.x, y1, b1.z), Vector3(b0.x, y1, b0.z), Vector3.UP, color.lightened(0.12))


static func _add_rooftop(result: Result, polygon: PackedVector2Array, y: float, style: Dictionary, rng: RandomNumberGenerator) -> void:
	var count: int = style["rooftop_units"]
	var base := y
	var bounds := BuildingStyle.footprint_bounds(polygon)
	var inner := _inset_polygon(polygon, 1.6)
	if inner.size() < 3:
		inner = polygon
	var placed := 0
	var attempts := 0
	while placed < count and attempts < 14:
		attempts += 1
		var p := Vector2(bounds.position.x + rng.randf() * bounds.size.x, bounds.position.y + rng.randf() * bounds.size.y)
		var sx := rng.randf_range(1.6, 3.6)
		var sz := rng.randf_range(1.6, 3.4)
		var sy := rng.randf_range(1.4, 2.8)
		var ok := true
		for corner in [Vector2(-sx, -sz), Vector2(sx, -sz), Vector2(sx, sz), Vector2(-sx, sz)]:
			if not Geometry2D.is_point_in_polygon(p + corner * 0.5, inner):
				ok = false
				break
		if not ok:
			continue
		_add_box(result.details, Vector3(p.x, base + sy * 0.5, p.y), Vector3(sx, sy, sz), Color("#8d9193"))
		placed += 1
		result.rooftop_units += 1
	if bool(style["water_tank"]):
		var c := _interior_point(inner, rng)
		if c.x < INF:
			var tank_colors := [Color("#3d79b5"), Color("#d98531"), Color("#a3a9ac")]
			_add_cylinder(result.details, Vector3(c.x, base + 0.9, c.y), 0.85, 1.5, 8, tank_colors[rng.randi() % tank_colors.size()])
			result.rooftop_units += 1


static func _interior_point(polygon: PackedVector2Array, rng: RandomNumberGenerator) -> Vector2:
	var bounds := BuildingStyle.footprint_bounds(polygon)
	for i in range(16):
		var p := Vector2(bounds.position.x + rng.randf() * bounds.size.x, bounds.position.y + rng.randf() * bounds.size.y)
		if Geometry2D.is_point_in_polygon(p, polygon):
			return p
	return Vector2(INF, INF)


static func _add_mosque_features(buf: Buf, polygon: PackedVector2Array, wall_y: float, wall_color: Color, rng: RandomNumberGenerator) -> bool:
	var bounds := BuildingStyle.footprint_bounds(polygon)
	var center := Vector2.ZERO
	for p in polygon:
		center += p
	center /= float(polygon.size())
	if not Geometry2D.is_point_in_polygon(center, polygon):
		center = bounds.get_center()
		if not Geometry2D.is_point_in_polygon(center, polygon):
			return false
	var span := minf(bounds.size.x, bounds.size.y)
	var radius := clampf(span * 0.3, 2.0, 7.0)
	var dome_colors := [Color("#5d8c72"), Color("#7a9b86"), Color("#c9a640"), Color("#8f9ea6")]
	var dome_color: Color = dome_colors[rng.randi() % dome_colors.size()]
	var rings := 5
	var segments := 12
	var base_y := wall_y
	var prev: Array[Vector3] = []
	for s in range(segments):
		var angle := TAU * float(s) / float(segments)
		prev.append(Vector3(center.x + cos(angle) * radius, base_y, center.y + sin(angle) * radius))
	var inside := Vector3(center.x, base_y, center.y)
	for r in range(1, rings + 1):
		var phi := (PI * 0.5) * float(r) / float(rings)
		var ring_radius := cos(phi) * radius
		var ring_y := base_y + sin(phi) * radius * 0.85
		var cur: Array[Vector3] = []
		for s in range(segments):
			var angle := TAU * float(s) / float(segments)
			cur.append(Vector3(center.x + cos(angle) * ring_radius, ring_y, center.y + sin(angle) * ring_radius))
		for s in range(segments):
			var n := (s + 1) % segments
			_emit_auto(buf, prev[s], prev[n], cur[n], dome_color, inside)
			if r < rings:
				_emit_auto(buf, prev[s], cur[n], cur[s], dome_color, inside)
		prev = cur
	# pucuk dome
	_add_box(buf, Vector3(center.x, base_y + radius * 0.85 + 0.45, center.y), Vector3(0.18, 0.9, 0.18), Color("#c9a640"))
	# menara
	var corner := polygon[0]
	var best := -INF
	for p in polygon:
		var score := p.x + p.y
		if score > best:
			best = score
			corner = p
	var to_center := (center - corner).normalized()
	var minaret := corner + to_center * 1.4
	if Geometry2D.is_point_in_polygon(minaret, polygon):
		var tower_h := rng.randf_range(11.0, 16.0)
		_add_box(buf, Vector3(minaret.x, wall_y + tower_h * 0.5, minaret.y), Vector3(1.4, tower_h, 1.4), wall_color.lightened(0.05))
		_add_box(buf, Vector3(minaret.x, wall_y + tower_h + 0.25, minaret.y), Vector3(2.0, 0.5, 2.0), wall_color.darkened(0.1))
		_add_cylinder(buf, Vector3(minaret.x, wall_y + tower_h + 1.2, minaret.y), 0.5, 1.4, 8, dome_color)
		_add_box(buf, Vector3(minaret.x, wall_y + tower_h + 2.2, minaret.y), Vector3(0.14, 1.2, 0.14), Color("#c9a640"))
	return true


# ---------------------------------------------------------------- LOD sederhana

static func _add_simple(buf: Buf, polygon: PackedVector2Array, y0: float, y1: float, wall_color: Color, roof_color: Color, roof_shape: String, roof_height: float) -> void:
	# sedikit lebih kecil dari mesh detail agar tidak berebut kedalaman saat tumpang tindih
	var shrunk := Geometry2D.offset_polygon(polygon, -0.08, Geometry2D.JOIN_MITER)
	var poly := polygon
	if shrunk.size() == 1 and shrunk[0].size() >= 3:
		poly = shrunk[0]
	var signed := _signed_area(poly)
	var col := Color(wall_color.r, wall_color.g, wall_color.b)
	var top := y1 - 0.04
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if a.distance_squared_to(b) < 0.0004:
			continue
		var n := _outward_normal(a, b, signed)
		var a0 := Vector3(a.x, y0, a.y)
		var b0 := Vector3(b.x, y0, b.y)
		var a1 := Vector3(a.x, top, a.y)
		var b1 := Vector3(b.x, top, b.y)
		_emit(buf, a0, a1, b1, n, col)
		_emit(buf, a0, b1, b0, n, col)
	var rc := Color(roof_color.r, roof_color.g, roof_color.b)
	var roof_y := top + (roof_height * 0.45 if roof_shape != "flat" else 0.0)
	_add_flat_roof(buf, poly, roof_y, rc)
