class_name BuildingLayer
extends Node3D
## Lapisan bangunan dunia (G1-A3): membagi bangunan ke sel 128 m, membangun mesh
## berfasad per sel, memberi LOD jarak jauh, dan mengaktifkan tabrakan hanya di dekat pemain.
##
## Pemakaian:
##   var layer := BuildingLayer.new()
##   add_child(layer)
##   layer.build(buildings, sync)   # sync=true membangun semua sekaligus (uji, headless)
##   layer.set_night_amount(0.0..1.0)
##
## Pada mode bertahap (sync=false) sel dibangun terdekat lebih dulu, dengan anggaran
## waktu per frame, jadi tidak ada hentakan frame saat memuat (penting untuk HP dan Web
## yang tidak punya thread).

signal progress_changed(built_cells: int, total_cells: int)
signal finished

const CELL_SIZE := 128.0
const DETAIL_RANGE := 240.0
const FAR_RANGE := 1600.0
const COLLISION_RANGE := 130.0
const FRAME_BUDGET_MS := 7.0
const FOCUS_INTERVAL := 0.25

const FACADE_SHADER := preload("res://modules/world/shaders/building_facade.gdshader")

static var _wall_material: ShaderMaterial
static var _detail_material: StandardMaterial3D
static var _simple_material: StandardMaterial3D

var building_count := 0
var window_cells := 0
var pitched_roofs := 0
var rooftop_units := 0
var stepped := 0
var domes := 0
var tagged_roofs := 0
var skipped := 0
var detail_triangles := 0
var simple_triangles := 0
var built_cells := 0
var total_cells := 0
var is_building := false
var focus_override := Vector3(INF, INF, INF)

var _pending: Array = []  # [{key, buildings, distance}]
var _cells: Dictionary = {}  # Vector2i -> Dictionary(node, collision_faces, body, ...)
var _focus_timer := 0.0
var _night := 0.0


static func wall_material() -> ShaderMaterial:
	if _wall_material == null:
		_wall_material = ShaderMaterial.new()
		_wall_material.shader = FACADE_SHADER
	return _wall_material


static func detail_material() -> StandardMaterial3D:
	if _detail_material == null:
		_detail_material = StandardMaterial3D.new()
		_detail_material.vertex_color_use_as_albedo = true
		_detail_material.vertex_color_is_srgb = true
		_detail_material.roughness = 0.88
		_detail_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _detail_material


static func simple_material() -> StandardMaterial3D:
	if _simple_material == null:
		_simple_material = StandardMaterial3D.new()
		_simple_material.vertex_color_use_as_albedo = true
		_simple_material.vertex_color_is_srgb = true
		_simple_material.roughness = 0.92
	return _simple_material


func set_night_amount(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)
	wall_material().set_shader_parameter("night", _night)


func get_night_amount() -> float:
	return _night


static func cell_key(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x / CELL_SIZE), floori(position.y / CELL_SIZE))


func build(buildings: Array, sync := true) -> void:
	clear()
	var buckets: Dictionary = {}
	for value in buildings:
		if typeof(value) != TYPE_DICTIONARY:
			continue
		var polygon := BuildingGeometry.polygon_from_building(value)
		if polygon.size() < 3:
			skipped += 1
			continue
		var center := BuildingStyle.footprint_bounds(polygon).get_center()
		var key := cell_key(center)
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(value)
	var focus := _current_focus()
	for key in buckets:
		var cell_center := (Vector2(key) + Vector2(0.5, 0.5)) * CELL_SIZE
		var dist := cell_center.distance_to(Vector2(focus.x, focus.z)) if focus.x < INF else 0.0
		_pending.append({"key": key, "buildings": buckets[key], "distance": dist})
	_pending.sort_custom(func(a, b): return float(a["distance"]) < float(b["distance"]))
	total_cells = _pending.size()
	is_building = total_cells > 0
	if sync:
		while not _pending.is_empty():
			_build_cell(_pending.pop_front())
		_finish()
	set_process(true)


func clear() -> void:
	for child in get_children():
		child.queue_free()
	_cells.clear()
	_pending.clear()
	building_count = 0
	window_cells = 0
	pitched_roofs = 0
	rooftop_units = 0
	stepped = 0
	domes = 0
	tagged_roofs = 0
	skipped = 0
	detail_triangles = 0
	simple_triangles = 0
	built_cells = 0
	total_cells = 0
	is_building = false


func _process(delta: float) -> void:
	if not _pending.is_empty():
		var started := Time.get_ticks_usec()
		while not _pending.is_empty():
			_build_cell(_pending.pop_front())
			if float(Time.get_ticks_usec() - started) / 1000.0 > FRAME_BUDGET_MS:
				break
		progress_changed.emit(built_cells, total_cells)
		if _pending.is_empty():
			_finish()
	_focus_timer -= delta
	if _focus_timer <= 0.0:
		_focus_timer = FOCUS_INTERVAL
		update_focus(_current_focus())


func _finish() -> void:
	is_building = false
	progress_changed.emit(built_cells, total_cells)
	finished.emit()


func _current_focus() -> Vector3:
	if focus_override.x < INF:
		return focus_override
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			return camera.global_position
	return Vector3(INF, INF, INF)


func _build_cell(job: Dictionary) -> void:
	var key: Vector2i = job["key"]
	var result := BuildingGeometry.build(job["buildings"])
	building_count += result.building_count
	window_cells += result.window_cells
	pitched_roofs += result.pitched_roofs
	rooftop_units += result.rooftop_units
	stepped += result.stepped
	domes += result.domes
	tagged_roofs += result.tagged_roofs
	skipped += result.skipped
	built_cells += 1
	var cell_node := Node3D.new()
	cell_node.name = "Sel_%d_%d" % [key.x, key.y]
	add_child(cell_node)

	var detail_mesh := ArrayMesh.new()
	var wall_surface := result.walls.to_mesh_surface(detail_mesh)
	if wall_surface >= 0:
		detail_mesh.surface_set_material(wall_surface, wall_material())
	var detail_surface := result.details.to_mesh_surface(detail_mesh)
	if detail_surface >= 0:
		detail_mesh.surface_set_material(detail_surface, detail_material())
	detail_triangles += result.walls.triangle_count() + result.details.triangle_count()
	if detail_mesh.get_surface_count() > 0:
		var detail := MeshInstance3D.new()
		detail.name = "Detail"
		detail.mesh = detail_mesh
		detail.visibility_range_end = DETAIL_RANGE
		detail.visibility_range_end_margin = 14.0
		detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		cell_node.add_child(detail)

	var simple_mesh := ArrayMesh.new()
	var simple_surface := result.simple.to_mesh_surface(simple_mesh)
	if simple_surface >= 0:
		simple_mesh.surface_set_material(simple_surface, simple_material())
		simple_triangles += result.simple.triangle_count()
		var far := MeshInstance3D.new()
		far.name = "Jauh"
		far.mesh = simple_mesh
		far.visibility_range_begin = DETAIL_RANGE - 10.0
		far.visibility_range_begin_margin = 10.0
		far.visibility_range_end = FAR_RANGE
		far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		cell_node.add_child(far)

	_cells[key] = {
		"node": cell_node,
		"faces": result.collision,
		"body": null,
		"center": (Vector2(key) + Vector2(0.5, 0.5)) * CELL_SIZE,
	}
	progress_changed.emit(built_cells, total_cells)
	var focus := _current_focus()
	if focus.x < INF:
		_update_cell_collision(_cells[key], focus)


## Aktifkan tabrakan bangunan hanya di sel dekat `position`.
func update_focus(position: Vector3) -> void:
	if position.x == INF:
		return
	for key in _cells:
		_update_cell_collision(_cells[key], position)


func _update_cell_collision(cell: Dictionary, focus: Vector3) -> void:
	var center: Vector2 = cell["center"]
	var near := center.distance_to(Vector2(focus.x, focus.z)) <= COLLISION_RANGE + CELL_SIZE * 0.75
	var body: StaticBody3D = cell["body"]
	if near and body == null:
		var faces: PackedVector3Array = cell["faces"]
		if faces.is_empty():
			return
		body = StaticBody3D.new()
		body.name = "Tabrakan"
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		(cell["node"] as Node3D).add_child(body)
		cell["body"] = body
	elif body != null:
		var collider := body.get_child(0) as CollisionShape3D
		if collider != null and collider.disabled == near:
			collider.disabled = not near


func active_collision_cells() -> int:
	var count := 0
	for key in _cells:
		var body: StaticBody3D = _cells[key]["body"]
		if body != null:
			var collider := body.get_child(0) as CollisionShape3D
			if collider != null and not collider.disabled:
				count += 1
	return count


func cell_count() -> int:
	return _cells.size()
